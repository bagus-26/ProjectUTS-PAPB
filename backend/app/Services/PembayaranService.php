<?php

namespace App\Services;

use App\Exceptions\ApiException;
use App\Exceptions\XenditException;
use App\Models\Pesanan;
use App\Support\KanalXendit;
use App\Support\StatusPesanan;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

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
                'Pembayaran Test Xendit belum dikonfigurasi pada server. Gunakan Secret Key Test (xnd_development_...).',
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
            $kodeGalatXendit = is_array($exception->respons)
                ? ($exception->respons['error_code'] ?? null)
                : null;
            $kunciBelumLive = $kodeGalatXendit === 'KEY_NOT_LIVE';

            Log::error('Pembuatan invoice Xendit gagal.', [
                'pesanan_id' => $pesanan->id,
                'pesan' => $exception->getMessage(),
                'respons' => $exception->respons,
            ]);

            if ($kunciBelumLive) {
                throw new ApiException(
                    'Pembayaran online belum aktif. Pesanan sudah tersimpan; hubungi admin toko.',
                    503,
                    ['alasan' => 'xendit_key_not_live'],
                );
            }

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
    public function sinkronkan(Pesanan $pesanan, bool $paksa = false): Pesanan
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

        if ($paksa) {
            Cache::put($kunciCache, true, 5);
        } elseif (! Cache::add($kunciCache, true, 5)) {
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
     * Memproses pengembalian dana untuk pesanan yang sudah dibatalkan.
     *
     * Pesanan Xendit memakai Refund API; bila gateway tidak tersedia atau
     * menolak, status refund dicatat agar admin dapat mencoba ulang atau
     * menyelesaikan transfer manual.
     */
    public function prosesRefund(Pesanan $pesanan, ?string $catatanAdmin = null): Pesanan
    {
        $pesanan->loadMissing('metodePembayaran');

        if ($pesanan->status !== StatusPesanan::DIBATALKAN) {
            throw new ApiException('Refund hanya dapat diproses untuk pesanan yang dibatalkan.', 409);
        }

        if ($pesanan->refund_status === 'berhasil') {
            return $pesanan;
        }

        $pesanan->forceFill([
            'refund_amount' => (int) ($pesanan->refund_amount ?? $pesanan->total),
            'refund_rekening_tujuan' => $pesanan->refund_rekening_tujuan
                ?: $pesanan->permintaan_batal_rekening,
        ]);

        if ($catatanAdmin !== null && trim($catatanAdmin) !== '') {
            $pesanan->refund_catatan_admin = trim($catatanAdmin);
        }

        $invoiceId = trim((string) $pesanan->xendit_invoice_id);
        $alasanManual = null;

        if (! self::memakaiXendit($pesanan)) {
            $alasanManual = 'Pesanan tidak memakai pembayaran Xendit.';
        } elseif ($invoiceId === '') {
            $alasanManual = 'ID invoice Xendit tidak tersedia untuk refund otomatis.';
        } elseif (! $this->xendit->siap()) {
            $alasanManual = 'Xendit belum dikonfigurasi pada server.';
        }

        if ($alasanManual !== null) {
            $pesanan->forceFill([
                'refund_status' => 'perlu_manual',
                'refund_method' => null,
                'refund_failure_reason' => $alasanManual,
            ])->save();

            return $pesanan;
        }

        try {
            $refund = $this->xendit->buatRefund($pesanan, 'CANCELLATION');
        } catch (XenditException $exception) {
            Log::warning('Refund otomatis Xendit gagal.', [
                'pesanan_id' => $pesanan->id,
                'pesan' => $exception->getMessage(),
            ]);

            $pesanan->forceFill([
                'refund_status' => 'gagal',
                'refund_method' => 'Xendit',
                'refund_failure_reason' => Str::limit($exception->getMessage(), 255),
            ])->save();

            return $pesanan;
        }

        $statusXendit = strtoupper(trim((string) ($refund['status'] ?? 'PENDING')));
        $berhasil = in_array($statusXendit, ['SUCCEEDED', 'SUCCESS', 'COMPLETED'], true);
        $gagal = in_array($statusXendit, ['FAILED', 'CANCELLED', 'VOIDED'], true);

        $perubahan = [
            'refund_amount' => (int) ($pesanan->refund_amount ?? $pesanan->total),
            'refund_method' => 'Xendit',
            'xendit_refund_id' => isset($refund['id']) && $refund['id'] !== ''
                ? (string) $refund['id']
                : $pesanan->xendit_refund_id,
            'refund_status' => $berhasil ? 'berhasil' : ($gagal ? 'gagal' : 'diproses'),
            'refund_failure_reason' => $gagal
                ? Str::limit((string) ($refund['failure_reason'] ?? $refund['failure_code'] ?? 'Xendit menyatakan refund gagal.'), 255)
                : null,
        ];

        if ($berhasil) {
            $perubahan['refunded_at'] = $pesanan->refunded_at ?? now();
        }

        $pesanan->forceFill($perubahan)->save();

        return $pesanan;
    }

    /**
     * Menandai refund yang ditransfer manual oleh admin sebagai selesai.
     */
    public function selesaikanRefundManual(Pesanan $pesanan, string $catatan, ?string $rekening = null): Pesanan
    {
        if ($pesanan->status !== StatusPesanan::DIBATALKAN) {
            throw new ApiException('Refund hanya dapat diselesaikan untuk pesanan yang dibatalkan.', 409);
        }

        $rekeningFinal = $rekening !== null && trim($rekening) !== ''
            ? trim($rekening)
            : ($pesanan->refund_rekening_tujuan ?: $pesanan->permintaan_batal_rekening);

        $pesanan->forceFill([
            'refund_status' => 'berhasil',
            'refund_amount' => (int) ($pesanan->refund_amount ?? $pesanan->total),
            'refund_method' => 'Transfer Manual',
            'refund_rekening_tujuan' => $rekeningFinal,
            'refund_failure_reason' => null,
            'refund_catatan_admin' => trim($catatan) !== '' ? trim($catatan) : 'Refund ditransfer manual oleh admin.',
            'refunded_at' => $pesanan->refunded_at ?? now(),
        ])->save();

        return $pesanan;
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
