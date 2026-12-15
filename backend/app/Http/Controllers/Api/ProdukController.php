<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Produk;
use App\Services\ProdukService;
use App\Support\AturanProduk;
use App\Support\FormatProduk;
use App\Support\PaginasiApi;
use App\Support\ResponsApi;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class ProdukController extends Controller
{
    public function __construct(
        private readonly ProdukService $produkService,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $query = $this->produkService
            ->queryDaftarPelanggan($request->query('kategori'), $request->query('cari'));

        if (PaginasiApi::diminta($request)) {
            $paginator = $query->paginate(
                PaginasiApi::perHalaman($request),
                ['*'],
                'halaman',
                PaginasiApi::halaman($request),
            );
            $items = collect($paginator->items())->map(fn (Produk $item): array => FormatProduk::item($item))->values();

            return ResponsApi::sukses($items, 'Daftar produk berhasil diambil', 200, PaginasiApi::meta($paginator));
        }

        $produk = $query
            ->get()
            ->map(fn (Produk $item): array => FormatProduk::item($item));

        return ResponsApi::sukses($produk, 'Daftar produk berhasil diambil');
    }

    public function adminIndex(Request $request): JsonResponse
    {
        $produk = $this->produkService
            ->queryDaftar($request->query('kategori'), $request->query('cari'))
            ->get()
            ->map(fn (Produk $item): array => FormatProduk::item($item));

        return ResponsApi::sukses($produk, 'Daftar seluruh produk admin berhasil diambil');
    }

    public function show(string $id): JsonResponse
    {
        $produk = Produk::query()
            ->with(['varian' => fn ($query) => $query->where('aktif', true)->orderBy('id')])
            ->withAvg('ulasan as rating_rata_rata', 'rating')
            ->withCount('ulasan as jumlah_ulasan')
            ->where('tersedia', true)
            ->where('stok', '>', 0)
            ->find($id);

        if ($produk === null) {
            return ResponsApi::gagal('Produk tidak ditemukan.', 404);
        }

        return ResponsApi::sukses(FormatProduk::item($produk), 'Rincian produk berhasil diambil');
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate(AturanProduk::rules());
        $produk = $this->produkService->buat($data);

        return ResponsApi::sukses(FormatProduk::item($produk), 'Produk berhasil ditambahkan', 201);
    }

    public function update(Request $request, string $id): JsonResponse
    {
        $produk = Produk::query()->find($id);

        if ($produk === null) {
            return ResponsApi::gagal('Produk tidak ditemukan.', 404);
        }

        $produk = $this->produkService->ubah($produk, $request->validate(AturanProduk::rules()));

        return ResponsApi::sukses(FormatProduk::item($produk), 'Produk berhasil diperbarui');
    }

    public function destroy(string $id): JsonResponse
    {
        $produk = Produk::query()->find($id);

        if ($produk === null) {
            return ResponsApi::gagal('Produk tidak ditemukan.', 404);
        }

        $this->produkService->hapus($produk);

        return ResponsApi::sukses(['id' => $produk->id], 'Produk berhasil dihapus');
    }

    public function ubahStok(Request $request, string $id): JsonResponse
    {
        $produk = Produk::query()->find($id);

        if ($produk === null) {
            return ResponsApi::gagal('Produk tidak ditemukan.', 404);
        }

        $data = $request->validate([
            'stok' => ['required', 'integer', 'min:0'],
            'aksi' => ['nullable', 'string', Rule::in(['tambah', 'kurang', 'set'])],
        ]);

        $stok = match ($data['aksi'] ?? 'set') {
            'tambah' => $produk->stok + 1,
            'kurang' => max(0, $produk->stok - 1),
            default => (int) $data['stok'],
        };

        $produk->update(['stok' => $stok]);

        return ResponsApi::sukses(FormatProduk::item($produk), 'Stok produk berhasil diperbarui');
    }
}
