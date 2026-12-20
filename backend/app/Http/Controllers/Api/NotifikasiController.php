<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Notifikasi;
use App\Models\Pesanan;
use App\Support\ResponsApi;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class NotifikasiController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $pelangganId = $this->pelangganId($request);

        $rawItems = Notifikasi::query()
            ->where('user_id', $pelangganId)
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->limit(50)
            ->get();

        // Petakan nomor_pesanan yang disebut di teks ke pesanan_id untuk notifikasi lama.
        $nomorDitemukan = [];
        foreach ($rawItems as $item) {
            if ($item->pesanan_id === null && preg_match('/\b(MY[A-Z0-9-]{4,})\b/', (string) $item->pesan, $m) === 1) {
                $nomorDitemukan[] = $m[1];
            }
        }
        $petaPesanan = $nomorDitemukan === []
            ? []
            : Pesanan::query()
                ->where('pelanggan_id', $pelangganId)
                ->whereIn('nomor_pesanan', array_values(array_unique($nomorDitemukan)))
                ->pluck('id', 'nomor_pesanan')
                ->all();

        $items = $rawItems->map(fn (Notifikasi $item): array => $this->payload($item, $petaPesanan));

        $belumDibaca = Notifikasi::query()
            ->where('user_id', $pelangganId)
            ->where('is_read', false)
            ->count();

        return ResponsApi::sukses([
            'jumlah_belum_dibaca' => $belumDibaca,
            'items' => $items->values(),
        ], 'Daftar notifikasi berhasil diambil');
    }

    public function markAllRead(Request $request): JsonResponse
    {
        Notifikasi::query()
            ->where('user_id', $this->pelangganId($request))
            ->where('is_read', false)
            ->update(['is_read' => true]);

        return ResponsApi::sukses(['jumlah_belum_dibaca' => 0], 'Notifikasi ditandai terbaca');
    }

    public function markOneRead(Request $request, string $id): JsonResponse
    {
        $pelangganId = $this->pelangganId($request);

        $notifikasi = Notifikasi::query()
            ->where('user_id', $pelangganId)
            ->whereKey($id)
            ->first();

        if ($notifikasi === null) {
            return ResponsApi::gagal('Notifikasi tidak ditemukan.', 404);
        }

        if (! $notifikasi->is_read) {
            $notifikasi->update(['is_read' => true]);
        }

        $belumDibaca = Notifikasi::query()
            ->where('user_id', $pelangganId)
            ->where('is_read', false)
            ->count();

        return ResponsApi::sukses([
            'id' => $notifikasi->id,
            'is_read' => true,
            'jumlah_belum_dibaca' => $belumDibaca,
        ], 'Notifikasi ditandai terbaca');
    }

    /**
     * @param  array<string, int>  $petaPesanan
     * @return array<string, mixed>
     */
    private function payload(Notifikasi $item, array $petaPesanan = []): array
    {
        $pesananId = $item->pesanan_id;
        if ($pesananId === null && preg_match('/\b(MY[A-Z0-9-]{4,})\b/', (string) $item->pesan, $m) === 1) {
            $pesananId = isset($petaPesanan[$m[1]]) ? (int) $petaPesanan[$m[1]] : null;
        }

        return [
            'id' => $item->id,
            'judul' => $item->judul,
            'pesan' => $item->pesan,
            'tipe' => $item->tipe,
            'pesanan_id' => $pesananId,
            'data' => $item->data,
            'is_read' => $item->is_read,
            'created_at' => $item->created_at?->toIso8601String(),
        ];
    }
}
