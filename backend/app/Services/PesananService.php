<?php

namespace App\Services;

use App\Exceptions\ApiException;
use App\Models\DetailPesanan;
use App\Models\Pelanggan;
use App\Models\Pesanan;
use App\Models\Produk;
use App\Models\RiwayatStatusPesanan;
use App\Models\UserVoucher;
use App\Support\StatusPesanan;
use Illuminate\Support\Facades\DB;
use Throwable;

class PesananService
{
    public function __construct(
        private readonly NotifikasiService $notifikasiService,
    ) {}

    /**
     * Mengubah status pesanan dengan state machine yang sama untuk API dan admin,
     * serta mencatat jejak audit perubahan status beserta timestamp.
     *
     * @throws ApiException
     */
    public function ubahStatus(
        int $pesananId,
        string $statusBaru,
        ?int $pelangganId = null,
        string $aktor = 'sistem',
        ?string $catatan = null,
        ?string $alasanPembatalan = null,
    ): Pesanan {
        [$pesanan, $semulaSudahDibayar] = DB::transaction(function () use ($pesananId, $statusBaru, $pelangganId, $aktor, $catatan, $alasanPembatalan): array {
            $query = Pesanan::query()->with('kurir')->whereKey($pesananId);

            if ($pelangganId !== null) {
                $query->where('pelanggan_id', $pelangganId);
            }

            $pesanan = $query->lockForUpdate()->first();

            if ($pesanan === null) {
                throw new ApiException('Pesanan tidak ditemukan.', 404);
            }

            $semulaSudahDibayar = $pesanan->sudahDibayar()
                || $pesanan->status === StatusPesanan::MENUNGGU_KONFIRMASI;

            if (! StatusPesanan::boleh($pesanan->status, $statusBaru)) {
                throw new ApiException('Perubahan status pesanan tidak diizinkan.', 409, [
                    'status_sekarang' => $pesanan->status,
                    'status_diminta' => $statusBaru,
                ]);
            }

            // Permintaan atas nama pelanggan hanya boleh melakukan transisi
            // yang memang menjadi hak pelanggan (pembatalan sebelum bayar dan
            // konfirmasi pesanan diterima). Admin dan webhook tetap bebas
            // mengikuti state machine penuh.
            if ($pelangganId !== null && ! StatusPesanan::bolehPelanggan($pesanan->status, $statusBaru)) {
                throw new ApiException('Status pesanan ini hanya dapat diubah oleh admin atau sistem pembayaran.', 403, [
                    'alasan' => 'transisi_khusus_admin',
                    'status_sekarang' => $pesanan->status,
                    'status_diminta' => $statusBaru,
                ]);
            }

            $statusLama = $pesanan->status;
            $patokanLat = (float) ($pesanan->kurir?->patokan_latitude ?? config('toko.latitude', -7.9912));
            $patokanLng = (float) ($pesanan->kurir?->patokan_longitude ?? config('toko.longitude', 112.6208));

            if ($statusBaru === StatusPesanan::DIBATALKAN) {
                $this->kembalikanStok($pesanan);

                if ($pesanan->user_voucher_id !== null) {
                    UserVoucher::query()
                        ->whereKey($pesanan->user_voucher_id)
                        ->where('status', 'reserved')
                        ->lockForUpdate()
                        ->update(['status' => 'active']);
                }
            }

            $perubahan = ['status' => $statusBaru];
            if ($statusBaru === StatusPesanan::DIBAYAR) {
                $perubahan['dibayar_pada'] = $pesanan->dibayar_pada ?? now();
            }
            if ($statusBaru === StatusPesanan::DIPROSES) {
                if ($pesanan->kurir_latitude === null || $pesanan->kurir_longitude === null) {
                    $perubahan['kurir_latitude'] = $patokanLat;
                    $perubahan['kurir_longitude'] = $patokanLng;
                }
            }
            if ($statusBaru === StatusPesanan::DIKIRIM) {
                $perubahan['dikirim_at'] = $pesanan->dikirim_at ?? now();
                $perubahan['kurir_nama_petugas'] = $pesanan->kurir_nama_petugas ?? $pesanan->kurir?->nama ?? 'Kurir Toko';

                if (
                    ($pesanan->kurir_latitude === null || $pesanan->kurir_longitude === null)
                    && $pesanan->latitude !== null
                    && $pesanan->longitude !== null
                ) {
                    $perubahan['kurir_latitude'] = round($patokanLat + ($pesanan->latitude - $patokanLat) * 0.35, 6);
                    $perubahan['kurir_longitude'] = round($patokanLng + ($pesanan->longitude - $patokanLng) * 0.35, 6);
                } elseif ($pesanan->kurir_latitude === null || $pesanan->kurir_longitude === null) {
                    $perubahan['kurir_latitude'] = $patokanLat;
                    $perubahan['kurir_longitude'] = $patokanLng;
                }

                if ($pesanan->estimasi_tiba_menit === null) {
                    $latKurir = (float) ($perubahan['kurir_latitude'] ?? $pesanan->kurir_latitude);
                    $lngKurir = (float) ($perubahan['kurir_longitude'] ?? $pesanan->kurir_longitude);
                    $jarakSisa = app(OngkirJarakService::class)->jarakAntarTitikKm(
                        $latKurir,
                        $lngKurir,
                        $pesanan->latitude,
                        $pesanan->longitude,
                    );
                    $perubahan['estimasi_tiba_menit'] = $jarakSisa !== null
                        ? max(5, (int) round($jarakSisa * 3.5 + 5))
                        : 25;
                }
            }
            if ($statusBaru === StatusPesanan::SELESAI) {
                $perubahan['selesai_at'] = $pesanan->selesai_at ?? now();
            }

            $catatanRiwayat = $catatan;
            if ($statusBaru === StatusPesanan::DIBATALKAN) {
                $alasanBersih = trim((string) $alasanPembatalan);
                $alasanFinal = $alasanBersih !== ''
                    ? $alasanBersih
                    : ($pesanan->alasan_pembatalan ?: sprintf('Dibatalkan oleh %s tanpa alasan khusus.', $aktor));

                $perubahan['alasan_pembatalan'] = $alasanFinal;
                $perubahan['dibatalkan_oleh'] = $aktor;
                $perubahan['dibatalkan_pada'] = $pesanan->dibatalkan_pada ?? now();
                $catatanRiwayat = $catatan ?? sprintf('Dibatalkan oleh %s: %s', $aktor, $alasanFinal);
            }

            $pesanan->update($perubahan);

            RiwayatStatusPesanan::query()->create([
                'pesanan_id' => $pesanan->id,
                'status_lama' => $statusLama,
                'status_baru' => $statusBaru,
                'aktor' => $aktor,
                'catatan' => $catatanRiwayat ?? sprintf(
                    'Status berubah dari %s menjadi %s.',
                    StatusPesanan::label($statusLama),
                    StatusPesanan::label($statusBaru),
                ),
                'created_at' => now(),
            ]);

            if ($statusBaru === StatusPesanan::SELESAI) {
                $this->selesaikanReward($pesanan);
            }

            $pesanan = $pesanan->load([
                'pelanggan',
                'kurir',
                'metodePembayaran',
                'detail',
                'voucher.promo',
                'riwayatStatus',
            ]);

            return [$pesanan, $semulaSudahDibayar];
        });

        if ($pesanan->status === StatusPesanan::DIBATALKAN) {
            // Diselesaikan lewat container karena PembayaranService membutuhkan
            // PesananService; injeksi konstruktor akan membuat dependensi melingkar.
            $pembayaran = app(PembayaranService::class);
            $pembayaran->batalkanInvoice($pesanan);

            if ($semulaSudahDibayar && $pesanan->refund_status !== 'berhasil') {
                $pesanan = $pembayaran->prosesRefund($pesanan);
            }
        }

        // Push dikirim setelah transaksi commit; kegagalannya tidak membatalkan
        // perubahan status yang sudah tersimpan.
        $this->notifikasiService->statusPesanan($pesanan);

        return $pesanan;
    }

    /**
     * Memberikan poin reward dan menandai voucher pesanan sebagai terpakai.
     * Dijalankan sekali saat status berubah menjadi selesai.
     */
    private function selesaikanReward(Pesanan $pesanan): void
    {
        if ($pesanan->poin_diberikan > 0) {
            return;
        }

        $poin = intdiv((int) $pesanan->total, 10000) * 100;

        if ($poin > 0) {
            $pelanggan = Pelanggan::query()
                ->whereKey($pesanan->pelanggan_id)
                ->lockForUpdate()
                ->first();

            if ($pelanggan !== null) {
                $pelanggan->increment('poin', $poin);

                try {
                    $this->notifikasiService->catat(
                        $pelanggan->id,
                        'Poin reward bertambah',
                        sprintf(
                            'Pesanan %s selesai. Kamu mendapat %d poin reward.',
                            $pesanan->nomor_pesanan,
                            $poin,
                        ),
                        'poin',
                        ['pesanan_id' => (string) $pesanan->id],
                    );
                } catch (Throwable $exception) {
                    report($exception);
                }
            }

            $pesanan->forceFill(['poin_diberikan' => $poin])->save();
        }

        if ($pesanan->user_voucher_id !== null) {
            UserVoucher::query()
                ->whereKey($pesanan->user_voucher_id)
                ->where('status', 'reserved')
                ->update(['status' => 'used']);
        }
    }

    private function kembalikanStok(Pesanan $pesanan): void
    {
        $detail = DetailPesanan::query()
            ->where('pesanan_id', $pesanan->id)
            ->orderBy('produk_id')
            ->lockForUpdate()
            ->get();

        foreach ($detail->groupBy('produk_id') as $produkId => $items) {
            $produk = Produk::query()
                ->withTrashed()
                ->whereKey($produkId)
                ->lockForUpdate()
                ->first();

            if ($produk !== null) {
                $produk->increment('stok', (int) $items->sum('jumlah'));
            }
        }
    }
}
