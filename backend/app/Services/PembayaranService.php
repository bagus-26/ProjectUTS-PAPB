<?php

namespace App\Services;

use App\Exceptions\ApiException;
use App\Exceptions\XenditException;
use App\Models\Pesanan;
use App\Support\KanalXendit;
use App\Support\StatusPesanan;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Log;

/**
 * Menjembatani pesanan dengan Xendit: membuat tautan pembayaran,
 * menyinkronkan status invoice, dan memproses webhook.
 *
 * Status pesanan tetap mengikuti state machine `StatusPesanan`. Invoice yang
 * sudah dibayar dipetakan ke `menunggu_konfirmasi`, lalu admin meng-ACC
 * menjadi `dibayar` seperti alur simulasi sebelumnya.
 */
class PembayaranService
{
    public function __construct(
        private readonly XenditService $xendit,
        private readonly PesananService $pesananService,
    ) {}

    public static function memakaiXendit(?Pesanan $pesanan): bool
    {
        return KanalXendit::mendukung($pesanan?->metodePembayaran?->kode);
    }

    public function pastikanTerkonfigurasi(string $kodeMetode): void
    {
        if (KanalXendit::mendukung($kodeMetode) && ! $this->xendit->siap()) {
            throw new ApiException(
                'Pembayaran Xendit belum dikonfigurasi pada server. Atur XENDIT_SECRET_KEY terlebih dahulu.',
                503,
            );
        }
    }

    /**
     * Mengembalikan ringkasan pembayaran; invoice dibuat bila belum ada.
     * Kegagalan gateway tidak menggagalkan checkout yang sudah tersimpan.
     *
     * @return array<string, mixed>|null
     */
    public function pastikanInvoice(Pesanan $pesanan): ?array
    {
        if (! self::memakaiXendit($pesanan)) {
            return null;
        }

        if ($pesanan->status !== StatusPesanan::MENUNGGU_PEMBAYARAN) {
            return $this->ringkasan($pesanan);
        }

        $sudahAda = $pesanan->xendit_invoice_url !== null
            && $pesanan->xendit_invoice_url !== ''
            && $pesanan->xendit_status !== 'EXPIRED';

        if ($sudahAda) {
            return $this->ringkasan($pesanan);
        }

        $this->pastikanTerkonfigurasi((string) $pesanan->metodePembayaran?->kode);

        try {
            $invoice = $this->xendit->buatInvoice($pesanan, (string) $pesanan->metodePembayaran?->kode);
        } catch (XenditException $exception) {
            Log::error('Pembuatan invoice Xendit gagal.', [
                'pesanan_id' => $pesanan->id,
                'pesan' => $exception->getMessage(),
                'respons' => $exception->respons,
            ]);

            throw new ApiException(
                'Gagal membuat pembayaran Xendit. Periksa Secret Key dan konfigurasi akun Xendit.',
                502,
            );
        }

        $pesanan->forceFill([
            'xendit_invoice_id' => (string) ($invoice['id'] ?? ''),
            'xendit_invoice_url' => (string) ($invoice['invoice_url'] ?? ''),
            'xendit_status' => strtoupper((string) ($invoice['status'] ?? 'PENDING')),
            'dibayar_pada' => null,
        ])->save();

        return $this->ringkasan($pesanan);
    }

    /**
     * Menanyakan status invoice langsung ke Xendit. Dipakai saat rincian
     * pesanan dibuka agar status tetap mutakhir walau webhook belum masuk
     * (mis. saat pengembangan di localhost). Dibatasi 5 detik per pesanan.
     */
    public function sinkronkan(Pesanan $pesanan): Pesanan
    {
        if (! self::memakaiXendit($pesanan)) {
            return $pesanan;
        }

        if ($pesanan->status !== StatusPesanan::MENUNGGU_PEMBAYARAN) {
            return $pesanan;
        }

        if ($pesanan->xendit_invoice_id === null || $pesanan->xendit_invoice_id === '') {
            return $pesanan;
        }

        if (! $this->xendit->siap()) {
            return $pesanan;
        }

        $kunciCache = 'xendit-sinkron-'.$pesanan->id;

        if (! Cache::add($kunciCache, true, 5)) {
            return $pesanan;
        }

        $invoice = $this->xendit->ambilInvoice($pesanan->xendit_invoice_id);

        if ($invoice === null) {
            return $pesanan;
        }

        $this->terapkanStatus($pesanan, $invoice);

        return $pesanan->refresh()->load(['kurir', 'metodePembayaran', 'detail']);
    }

    /**
     * @param  array<string, mixed>  $payload
     * @return array{pesanan_id: int|null, diproses: bool, duplikat: bool, catatan: string}
     */
    public function tanganiCallback(array $payload): array
    {
        $externalId = trim((string) ($payload['external_id'] ?? ''));
        $invoiceId = trim((string) ($payload['id'] ?? ''));

        $pesanan = Pesanan::query()
            ->with('metodePembayaran')
            ->where('nomor_pesanan', $externalId)
            ->first();

        if ($pesanan === null && $invoiceId !== '') {
            $pesanan = Pesanan::query()
                ->with('metodePembayaran')
                ->where('xendit_invoice_id', $invoiceId)
                ->first();
        }

        if ($pesanan === null) {
            Log::warning('Callback Xendit tidak cocok dengan pesanan mana pun.', [
                'external_id' => $payload['external_id'] ?? null,
            ]);

            return [
                'pesanan_id' => null,
                'diproses' => false,
                'duplikat' => false,
                'catatan' => 'Pesanan tidak ditemukan untuk external_id tersebut.',
            ];
        }

        if (! self::memakaiXendit($pesanan)) {
            Log::warning('Callback Xendit diabaikan karena pesanan memakai metode non-Xendit.', [
                'pesanan_id' => $pesanan->id,
                'external_id' => $payload['external_id'] ?? null,
            ]);

            return [
                'pesanan_id' => $pesanan->id,
                'diproses' => false,
                'duplikat' => false,
                'catatan' => 'Pesanan memakai metode non-Xendit.',
            ];
        }

        return $this->terapkanStatus($pesanan, $payload, 'webhook_xendit');
    }

    /**
     * @param  array<string, mixed>  $payload
     * @return array{pesanan_id: int, diproses: bool, duplikat: bool, catatan: string}
     */
    private function terapkanStatus(Pesanan $pesanan, array $payload, string $aktor = 'sinkron_xendit'): array
    {
        $status = strtoupper(trim((string) ($payload['status'] ?? '')));
        $invoiceId = trim((string) ($payload['id'] ?? ''));
        $storedInvoiceId = trim((string) ($pesanan->xendit_invoice_id ?? ''));
        $externalId = trim((string) ($payload['external_id'] ?? ''));

        if ($storedInvoiceId === '') {
            return $this->tolakCallback($pesanan, 'Invoice Xendit untuk pesanan ini belum tercatat.');
        }

        if ($invoiceId !== '' && $invoiceId !== $storedInvoiceId) {
            return $this->tolakCallback($pesanan, 'ID invoice Xendit tidak cocok dengan pesanan.');
        }

        if ($externalId !== '' && $externalId !== $pesanan->nomor_pesanan) {
            return $this->tolakCallback($pesanan, 'external_id Xendit tidak cocok dengan nomor pesanan.');
        }

        $statusPembayaran = in_array($status, ['PAID', 'SETTLED'], true);
        $sudahDibayar = in_array($pesanan->status, [
            StatusPesanan::DIBAYAR,
            StatusPesanan::DIPROSES,
            StatusPesanan::DIKIRIM,
            StatusPesanan::SELESAI,
        ], true);

        if ($statusPembayaran && ! $sudahDibayar && $pesanan->status !== StatusPesanan::DIBATALKAN) {
            $nominal = $this->nominalPembayaran($payload);

            if ($nominal === null || $nominal !== (int) $pesanan->total) {
                return $this->tolakCallback(
                    $pesanan,
                    'Nominal pembayaran Xendit tidak sesuai dengan total pesanan.',
                );
            }
        }

        $perubahan = [];

        if ($status !== '') {
            $perubahan['xendit_status'] = $status;
        }

        if ($invoiceId !== '') {
            $perubahan['xendit_invoice_id'] = $invoiceId;
        }

        if ($statusPembayaran) {
            if ($pesanan->status === StatusPesanan::DIBATALKAN) {
                Log::warning('Pembayaran Xendit diterima untuk pesanan yang sudah dibatalkan.', [
                    'pesanan_id' => $pesanan->id,
                    'invoice_id' => $invoiceId !== '' ? $invoiceId : $pesanan->xendit_invoice_id,
                ]);
            } else {
                $perubahan['dibayar_pada'] = $pesanan->dibayar_pada ?? now();
            }
        }

        if ($perubahan !== []) {
            $pesanan->forceFill($perubahan)->save();
        }

        if (! $statusPembayaran) {
            return [
                'pesanan_id' => $pesanan->id,
                'diproses' => false,
                'duplikat' => false,
                'catatan' => 'Status Xendit masih '.$status.'.',
            ];
        }

        if ($sudahDibayar) {
            return [
                'pesanan_id' => $pesanan->id,
                'diproses' => false,
                'duplikat' => true,
                'catatan' => 'Notifikasi duplikat — status pesanan sudah '.$pesanan->status.'.',
            ];
        }

        if (! in_array($pesanan->status, [
            StatusPesanan::MENUNGGU_PEMBAYARAN,
            StatusPesanan::MENUNGGU_KONFIRMASI,
        ], true)) {
            return [
                'pesanan_id' => $pesanan->id,
                'diproses' => false,
                'duplikat' => false,
                'catatan' => 'Transisi dilewati karena status sekarang '.$pesanan->status.'.',
            ];
        }

        try {
            $this->pesananService->ubahStatus(
                $pesanan->id,
                StatusPesanan::DIBAYAR,
                aktor: $aktor,
                catatan: 'Pembayaran terverifikasi otomatis via '.$aktor.' ('.$status.').',
            );

            return [
                'pesanan_id' => $pesanan->id,
                'diproses' => true,
                'duplikat' => false,
                'catatan' => 'Status pesanan diperbarui otomatis menjadi dibayar.',
            ];
        } catch (ApiException $exception) {
            // Callback ganda atau admin sudah memproses pesanan: abaikan.
            Log::info('Transisi status setelah pembayaran Xendit dilewati.', [
                'pesanan_id' => $pesanan->id,
                'pesan' => $exception->getMessage(),
            ]);

            return [
                'pesanan_id' => $pesanan->id,
                'diproses' => false,
                'duplikat' => true,
                'catatan' => $exception->getMessage(),
            ];
        }
    }

    /**
     * @return array{pesanan_id: int, diproses: bool, duplikat: bool, catatan: string}
     */
    private function tolakCallback(Pesanan $pesanan, string $catatan): array
    {
        Log::warning('Callback Xendit ditolak: '.$catatan, [
            'pesanan_id' => $pesanan->id,
            'nomor_pesanan' => $pesanan->nomor_pesanan,
        ]);

        return [
            'pesanan_id' => $pesanan->id,
            'diproses' => false,
            'duplikat' => false,
            'catatan' => $catatan,
        ];
    }

    /**
     * Mengambil nominal aktual yang dibayarkan dari payload Xendit
     * (`paid_amount`, dengan cadangan `amount`) dalam satuan rupiah bulat.
     *
     * @param  array<string, mixed>  $payload
     */
    private function nominalPembayaran(array $payload): ?int
    {
        $mentah = null;

        foreach (['paid_amount', 'amount'] as $kunci) {
            if (! array_key_exists($kunci, $payload) || $payload[$kunci] === null || $payload[$kunci] === '') {
                continue;
            }

            $mentah = $payload[$kunci];

            break;
        }

        if ($mentah === null || is_bool($mentah) || ! is_numeric($mentah)) {
            return null;
        }

        $angka = (float) $mentah;

        if (! is_finite($angka) || $angka < 0 || floor($angka) !== $angka) {
            return null;
        }

        return (int) $angka;
    }

    /**
     * Mengedaluwarsakan invoice Xendit milik pesanan yang baru dibatalkan agar
     * tautan pembayaran tidak lagi dapat dipakai. Kegagalan gateway tidak
     * membatalkan pembatalan yang sudah tersimpan.
     */
    public function batalkanInvoice(Pesanan $pesanan): void
    {
        if (! self::memakaiXendit($pesanan)) {
            return;
        }

        $invoiceId = trim((string) $pesanan->xendit_invoice_id);

        if ($invoiceId === '') {
            return;
        }

        if (in_array((string) $pesanan->xendit_status, ['PAID', 'SETTLED', 'EXPIRED'], true)) {
            return;
        }

        $invoice = $this->xendit->expireInvoice($invoiceId);

        if ($invoice === null) {
            return;
        }

        $pesanan->forceFill([
            'xendit_status' => strtoupper((string) ($invoice['status'] ?? 'EXPIRED')),
        ])->save();
    }

    /**
     * @return array<string, mixed>|null
     */
    public function ringkasan(Pesanan $pesanan): ?array
    {
        if (! self::memakaiXendit($pesanan)) {
            return null;
        }

        return [
            'kanal' => $pesanan->metodePembayaran?->kode,
            'invoice_id' => $pesanan->xendit_invoice_id,
            'invoice_url' => $pesanan->xendit_invoice_url,
            'status' => $pesanan->xendit_status,
            'dibayar_pada' => $pesanan->dibayar_pada?->toIso8601String(),
        ];
    }
}
