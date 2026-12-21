<?php

namespace App\Services;

use App\Exceptions\XenditException;
use App\Models\Pesanan;
use App\Support\KanalXendit;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Klien tipis untuk Xendit Invoice & Refund API.
 *
 * Operasi yang dipakai aplikasi: membuat invoice, mengambil status invoice,
 * mengedaluwarsakan invoice, membuat refund setelah pembayaran diterima,
 * dan mendaftarkan URL callback. Kredensial tidak pernah dikirim ke Flutter.
 */
class XenditService
{
    public function siap(): bool
    {
        return str_starts_with(
            trim((string) config('xendit.secret_key')),
            'xnd_development_',
        );
    }

    /**
     * @return array<string, mixed>
     *
     * @throws XenditException
     */
    public function buatInvoice(Pesanan $pesanan, string $kodeKanal): array
    {
        $kunci = trim((string) config('xendit.secret_key'));

        if ($kunci === '') {
            throw new XenditException('Kunci API Xendit belum diatur.');
        }

        if (str_starts_with($kunci, 'xnd_public_')) {
            throw new XenditException(
                'XENDIT_SECRET_KEY berisi Public Key. Gunakan Secret Key (xnd_development_...) dari menu API Keys.',
            );
        }

        $payload = [
            'external_id' => $pesanan->nomor_pesanan,
            'amount' => (int) $pesanan->total,
            'description' => sprintf('%s - %s', $pesanan->nomor_pesanan, config('app.name')),
            'currency' => 'IDR',
            'invoice_duration' => (int) config('xendit.invoice_duration', 86400),
            'customer' => [
                'given_names' => $pesanan->nama_penerima,
            ],
            'success_redirect_url' => $this->urlKembali('selesai', $pesanan->id),
            'failure_redirect_url' => $this->urlKembali('gagal', $pesanan->id),
            'should_send_email' => false,
            'locale' => 'id',
            ...KanalXendit::opsi($kodeKanal),
        ];

        $headers = [];
        $callbackUrl = trim((string) config('xendit.callback_url'));
        if ($callbackUrl !== '' && str_starts_with($callbackUrl, 'http')) {
            $headers['x-callback-url'] = $callbackUrl;
        }

        $response = $this->kirim('POST', '/v2/invoices', $payload, $headers);

        if (! $response->successful()) {
            throw new XenditException(
                sprintf('Xendit menolak pembuatan invoice (HTTP %d).', $response->status()),
                $response->json(),
            );
        }

        $data = $response->json();

        if (! is_array($data) || ! isset($data['id'], $data['invoice_url'])) {
            throw new XenditException('Respons invoice Xendit tidak lengkap.');
        }

        return $data;
    }

    /**
     * @return array<string, mixed>|null
     */
    public function ambilInvoice(string $invoiceId): ?array
    {
        try {
            $response = $this->kirim('GET', '/v2/invoices/'.$invoiceId);
        } catch (XenditException $exception) {
            Log::warning('Gagal menghubungi Xendit saat mengambil invoice.', [
                'invoice_id' => $invoiceId,
                'pesan' => $exception->getMessage(),
            ]);

            return null;
        }

        if ($response->status() === 404) {
            return null;
        }

        if (! $response->successful()) {
            Log::warning('Xendit mengembalikan galat saat mengambil invoice.', [
                'invoice_id' => $invoiceId,
                'status' => $response->status(),
            ]);

            return null;
        }

        $data = $response->json();

        return is_array($data) ? $data : null;
    }

    /**
     * @return array<string, mixed>|null
     */
    public function expireInvoice(string $invoiceId): ?array
    {
        if (! $this->siap()) {
            return null;
        }

        $invoiceId = trim($invoiceId);

        if ($invoiceId === '') {
            return null;
        }

        try {
            $response = $this->kirim('POST', '/invoices/'.$invoiceId.'/expire!');
        } catch (XenditException $exception) {
            Log::warning('Gagal menghubungi Xendit saat mengedaluwarsakan invoice.', [
                'invoice_id' => $invoiceId,
                'pesan' => $exception->getMessage(),
            ]);

            return null;
        }

        if (! $response->successful()) {
            Log::warning('Xendit menolak permintaan kedaluwarsa invoice.', [
                'invoice_id' => $invoiceId,
                'status' => $response->status(),
            ]);

            return null;
        }

        $data = $response->json();

        return is_array($data) ? $data : null;
    }

    /**
     * Memproses pengembalian dana melalui Xendit Refund API (`/refunds`).
     *
     * @return array<string, mixed>
     *
     * @throws XenditException
     */
    public function buatRefund(Pesanan $pesanan, string $alasan = 'CANCELLATION'): array
    {
        if (! $this->siap()) {
            throw new XenditException('Kunci API Xendit belum diatur.');
        }

        $invoiceId = trim((string) $pesanan->xendit_invoice_id);
        if ($invoiceId === '') {
            throw new XenditException('ID invoice Xendit tidak tersedia untuk refund otomatis.');
        }

        $alasanXendit = in_array($alasan, ['REQUESTED_BY_CUSTOMER', 'CANCELLATION', 'FRAUDULENT', 'DUPLICATE', 'OTHERS'], true)
            ? $alasan
            : 'CANCELLATION';

        $response = $this->kirim(
            'POST',
            '/refunds',
            [
                'invoice_id' => $invoiceId,
                'reference_id' => 'REFUND-'.$pesanan->nomor_pesanan,
                'reason' => $alasanXendit,
                'currency' => 'IDR',
                'amount' => (int) $pesanan->total,
                'metadata' => [
                    'pesanan_id' => $pesanan->id,
                    'nomor_pesanan' => $pesanan->nomor_pesanan,
                ],
            ],
            [
                'Idempotency-key' => 'refund-'.$pesanan->nomor_pesanan,
            ],
        );

        if (! $response->successful()) {
            $json = $response->json();
            $pesan = is_array($json) && isset($json['message'])
                ? (string) $json['message']
                : sprintf('Xendit menolak refund (HTTP %d).', $response->status());

            throw new XenditException($pesan, is_array($json) ? $json : null);
        }

        $data = $response->json();

        return is_array($data) ? $data : [];
    }

    /**
     * Mendaftarkan URL webhook invoice pada akun Xendit agar callback otomatis masuk.
     *
     * @return array<string, mixed>
     *
     * @throws XenditException
     */
    public function daftarkanWebhook(string $url): array
    {
        if (! $this->siap()) {
            throw new XenditException('Kunci API Xendit belum diatur.');
        }

        $response = $this->kirim('POST', '/callback_urls/invoice', [
            'url' => trim($url),
        ]);

        if (! $response->successful()) {
            $json = $response->json();
            $pesan = is_array($json) && isset($json['message'])
                ? (string) $json['message']
                : sprintf('Xendit menolak pendaftaran webhook (HTTP %d).', $response->status());

            throw new XenditException($pesan, is_array($json) ? $json : null);
        }

        $data = $response->json();

        return is_array($data) ? $data : [];
    }

    public function urlKembali(string $hasil, ?int $pesananId = null): string
    {
        $kunci = $hasil === 'gagal' ? 'failure_redirect_url' : 'success_redirect_url';
        $dikonfigurasi = trim((string) config('xendit.'.$kunci));
        $dasar = $dikonfigurasi !== '' ? $dikonfigurasi : url('/pembayaran/'.$hasil);

        if ($pesananId !== null && ! str_contains($dasar, 'pesanan_id=')) {
            $pemisah = str_contains($dasar, '?') ? '&' : '?';
            $dasar .= $pemisah.'pesanan_id='.$pesananId;
        }

        return $dasar;
    }

    /**
     * @param  array<string, mixed>  $payload
     * @param  array<string, string>  $headers
     *
     * @throws XenditException
     */
    private function kirim(string $metode, string $jalur, array $payload = [], array $headers = []): Response
    {
        $kunci = trim((string) config('xendit.secret_key'));
        if (! str_starts_with($kunci, 'xnd_development_')) {
            throw new XenditException(
                'Integrasi Xendit dikunci ke mode Test. Gunakan Secret Key Test (xnd_development_...).',
            );
        }

        $url = rtrim((string) config('xendit.base_url', 'https://api.xendit.co'), '/').$jalur;

        try {
            $permintaan = Http::withBasicAuth($kunci, '')
                ->acceptJson()
                ->asJson()
                ->withHeaders($headers)
                ->timeout((int) config('xendit.timeout', 15));

            return $metode === 'GET' ? $permintaan->get($url) : $permintaan->post($url, $payload);
        } catch (ConnectionException $exception) {
            throw new XenditException('Tidak dapat terhubung ke Xendit.', null, $exception);
        }
    }
}
