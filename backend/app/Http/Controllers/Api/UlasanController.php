<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Produk;
use App\Models\UlasanProduk;
use App\Support\ResponsApi;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class UlasanController extends Controller
{
    public function index(string $id): JsonResponse
    {
        $produk = Produk::query()->find($id);

        if ($produk === null) {
            return ResponsApi::gagal('Produk tidak ditemukan.', 404);
        }

        $ulasan = UlasanProduk::query()
            ->with('pelanggan:id,nama,avatar')
            ->where('produk_id', $produk->id)
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->get();

        $jumlah = $ulasan->count();
        $rata = $jumlah > 0 ? round((float) $ulasan->avg('rating'), 1) : 0.0;

        return ResponsApi::sukses([
            'rating_rata_rata' => $rata,
            'jumlah_ulasan' => $jumlah,
            'ulasan' => $ulasan->map(fn (UlasanProduk $item): array => [
                'id' => $item->id,
                'pelanggan_nama' => $item->pelanggan?->nama ?? 'Pelanggan',
                'pelanggan_avatar' => $item->pelanggan?->avatar,
                'rating' => $item->rating,
                'komentar' => $item->komentar,
                'created_at' => $item->created_at?->toIso8601String(),
            ])->values(),
        ], 'Ulasan produk berhasil diambil');
    }

    public function store(Request $request, string $id): JsonResponse
    {
        $produk = Produk::query()->find($id);

        if ($produk === null) {
            return ResponsApi::gagal('Produk tidak ditemukan.', 404);
        }

        $data = $request->validate([
            'rating' => ['required', 'integer', 'min:1', 'max:5'],
            'komentar' => ['nullable', 'string', 'max:500'],
            'pesanan_id' => ['nullable', 'integer', 'exists:pesanan,id'],
        ], [
            'rating.required' => 'Rating bintang wajib dipilih.',
            'rating.min' => 'Rating minimal 1 bintang.',
            'rating.max' => 'Rating maksimal 5 bintang.',
        ]);

        $pelangganId = $this->pelangganId($request);
        $pesananId = $data['pesanan_id'] ?? null;

        $ulasan = UlasanProduk::query()->updateOrCreate(
            [
                'pelanggan_id' => $pelangganId,
                'produk_id' => $produk->id,
                'pesanan_id' => $pesananId,
            ],
            [
                'rating' => (int) $data['rating'],
                'komentar' => isset($data['komentar']) && trim($data['komentar']) !== ''
                    ? trim($data['komentar'])
                    : null,
            ],
        );

        $ringkasan = UlasanProduk::query()
            ->where('produk_id', $produk->id)
            ->selectRaw('COUNT(*) as jumlah, AVG(rating) as rata')
            ->first();

        return ResponsApi::sukses([
            'id' => $ulasan->id,
            'rating' => $ulasan->rating,
            'komentar' => $ulasan->komentar,
            'rating_rata_rata' => $ringkasan && $ringkasan->rata !== null
                ? round((float) $ringkasan->rata, 1)
                : (float) $ulasan->rating,
            'jumlah_ulasan' => (int) ($ringkasan->jumlah ?? 1),
        ], 'Terima kasih atas ulasanmu!', 201);
    }
}
