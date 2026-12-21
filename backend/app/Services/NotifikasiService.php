<?php

namespace App\Services;

use App\Jobs\KirimPushNotifikasi;
use App\Models\Notifikasi;
use App\Models\Pesanan;
use App\Support\StatusPesanan;
use Throwable;

/**
 * Menyimpan notifikasi lonceng dan mengirimkannya sebagai push.
 */
class NotifikasiService
{
    /**
     * @param  array<string, mixed>  $data
     */
    public function catat(
        int $pelangganId,
        string $judul,
        string $pesan,
        string $tipe = 'umum',
        array $data = [],
    ): void {
        $pesananId = isset($data['pesanan_id']) && is_numeric($data['pesanan_id'])
            ? (int) $data['pesanan_id']
            : null;
        $meta = array_merge($data, ['tipe' => $tipe]);

        $notifikasi = Notifikasi::query()->create([
            'user_id' => $pelangganId,
            'judul' => $judul,
            'pesan' => $pesan,
            'tipe' => $tipe,
            'pesanan_id' => $pesananId,
            'data' => $meta,
        ]);

        KirimPushNotifikasi::dispatch($pelangganId, $judul, $pesan, array_merge($meta, [
            'notifikasi_id' => (string) $notifikasi->id,
        ]));
    }

    /**
     * Notifikasi status pesanan; kegagalan push tidak boleh menggagalkan
     * perubahan status yang sudah tersimpan.
     */
    public function statusPesanan(Pesanan $pesanan): void
    {
        if ($pesanan->pelanggan_id === null) {
            return;
        }

        [$judul, $pesan] = $this->pesanStatus($pesanan);

        try {
            $this->catat(
                (int) $pesanan->pelanggan_id,
                $judul,
                $pesan,
                'pesanan',
                ['pesanan_id' => (string) $pesanan->id],
            );
        } catch (Throwable $exception) {
            report($exception);
        }
    }

    /**
     * @return array{0: string, 1: string}
     */
    private function pesanStatus(Pesanan $pesanan): array
    {
        $nomor = $pesanan->nomor_pesanan;

        return match ($pesanan->status) {
            StatusPesanan::MENUNGGU_KONFIRMASI => [
                'Pembayaran diterima',
                "Pembayaran pesanan {$nomor} diterima. Admin akan segera mengonfirmasi.",
            ],
            StatusPesanan::DIBAYAR => [
                'Pesanan dikonfirmasi',
                "Pesanan {$nomor} sudah dikonfirmasi dan akan segera diproses.",
            ],
            StatusPesanan::DIPROSES => [
                'Pesanan sedang diproses',
                "Pesanan {$nomor} sedang disiapkan oleh dapur.",
            ],
            StatusPesanan::DIKIRIM => [
                'Pesanan dalam pengiriman',
                "Pesanan {$nomor} sedang diantar.".($pesanan->kurir?->nama ? ' Kurir: '.$pesanan->kurir->nama.'.' : ''),
            ],
            StatusPesanan::SELESAI => [
                'Pesanan selesai',
                "Pesanan {$nomor} sudah selesai. Terima kasih sudah memesan!",
            ],
            StatusPesanan::DIBATALKAN => [
                'Pesanan dibatalkan',
                "Pesanan {$nomor} telah dibatalkan.".($pesanan->alasan_pembatalan ? ' Alasan: '.$pesanan->alasan_pembatalan : ''),
            ],
            default => [
                'Status pesanan diperbarui',
                "Pesanan {$nomor} kini berstatus ".StatusPesanan::label($pesanan->status).'.',
            ],
        };
    }
}
