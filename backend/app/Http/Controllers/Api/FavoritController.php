<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\FavoritProduk;
use App\Models\Produk;
use App\Support\FormatProduk;
use App\Support\ResponsApi;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class FavoritController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $daftar = FavoritProduk::query()
            ->with([
                'produk' => fn ($query) => $query
                    ->with(['varian' => fn ($q) => $q->where('aktif', true)->orderBy('id')])
                    ->withAvg('ulasan as rating_rata_rata', 'rating')
                    ->withCount('ulasan as jumlah_ulasan'),
            ])
            ->where('pelanggan_id', $this->pelangganId($request))
            ->orderByDesc('id')
            ->get()
            ->filter(fn (FavoritProduk $fav): bool => $fav->produk !== null)
            ->map(fn (FavoritProduk $fav): array => FormatProduk::item($fav->produk))
            ->values();

        return ResponsApi::sukses($daftar, 'Daftar menu favorit berhasil diambil');
    }

    public function store(Request $request, string $produkId): JsonResponse
    {
        $produk = Produk::query()->find($produkId);

        if ($produk === null) {
            return ResponsApi::gagal('Produk tidak ditemukan.', 404);
        }

        FavoritProduk::query()->firstOrCreate([
            'pelanggan_id' => $this->pelangganId($request),
            'produk_id' => $produk->id,
        ]);

        return ResponsApi::sukses(['produk_id' => $produk->id], 'Menu ditambahkan ke favorit', 201);
    }

    public function destroy(Request $request, string $produkId): JsonResponse
    {
        FavoritProduk::query()
            ->where('pelanggan_id', $this->pelangganId($request))
            ->where('produk_id', (int) $produkId)
            ->delete();

        return ResponsApi::sukses(['produk_id' => (int) $produkId], 'Menu dihapus dari favorit');
    }
}
