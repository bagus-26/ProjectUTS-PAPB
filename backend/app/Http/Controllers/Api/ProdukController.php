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
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\Response;

class ProdukController extends Controller
{
    public function __construct(
        private readonly ProdukService $produkService,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $penawaranSpesial = $request->has('penawaran_spesial')
            ? $request->boolean('penawaran_spesial')
            : null;

        $query = $this->produkService
            ->queryDaftarPelanggan($request->query('kategori'), $request->query('cari'), $penawaranSpesial);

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
        $penawaranSpesial = $request->has('penawaran_spesial')
            ? $request->boolean('penawaran_spesial')
            : null;

        $produk = $this->produkService
            ->queryDaftar($request->query('kategori'), $request->query('cari'), $penawaranSpesial)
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

    public function gambar(string $id): Response
    {
        $produk = Produk::query()->find($id);

        if ($produk === null) {
            return response('Gambar produk tidak ditemukan.', 404);
        }

        $mime = is_string($produk->gambar_mime) && $produk->gambar_mime !== ''
            ? $produk->gambar_mime
            : 'image/jpeg';
        $headers = [
            'Content-Type' => $mime,
            'Cache-Control' => 'public, max-age=86400',
        ];

        if (is_string($produk->gambar_data) && $produk->gambar_data !== '') {
            $biner = base64_decode($produk->gambar_data, true);
            if ($biner !== false) {
                return response($biner, 200, $headers);
            }
        }

        if (is_string($produk->gambar) && $produk->gambar !== '') {
            if (str_starts_with($produk->gambar, 'http')) {
                return redirect()->away($produk->gambar);
            }
            if (Storage::disk('public')->exists($produk->gambar)) {
                return response(Storage::disk('public')->get($produk->gambar), 200, $headers);
            }
        }

        return response('Gambar produk tidak ditemukan.', 404);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $this->siapkanPayload($request);
        $produk = $this->produkService->buat($data);

        return ResponsApi::sukses(FormatProduk::item($produk), 'Produk berhasil ditambahkan', 201);
    }

    public function update(Request $request, string $id): JsonResponse
    {
        $produk = Produk::query()->find($id);

        if ($produk === null) {
            return ResponsApi::gagal('Produk tidak ditemukan.', 404);
        }

        $produk = $this->produkService->ubah($produk, $this->siapkanPayload($request, $produk));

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

    /**
     * @return array<string, mixed>
     */
    private function siapkanPayload(Request $request, ?Produk $produk = null): array
    {
        $data = $request->validate(AturanProduk::rules());

        if ($request->has('penawaran_spesial')) {
            $data['penawaran_spesial'] = $request->boolean('penawaran_spesial');
        }

        foreach (['label_penawaran', 'teks_penawaran'] as $kolomTeks) {
            if (array_key_exists($kolomTeks, $data)) {
                $bersih = trim((string) ($data[$kolomTeks] ?? ''));
                $data[$kolomTeks] = $bersih === '' ? null : $bersih;
            }
        }

        if (array_key_exists('diskon_persen', $data)) {
            $diskon = (int) $data['diskon_persen'];
            $data['diskon_persen'] = $diskon > 0 ? $diskon : null;
        }

        unset($data['gambar'], $data['hapus_gambar']);

        if ($request->hasFile('gambar')) {
            $berkas = $request->file('gambar');
            if ($produk !== null && is_string($produk->gambar) && $produk->gambar !== '' && ! str_starts_with($produk->gambar, 'http')) {
                Storage::disk('public')->delete($produk->gambar);
            }
            $data['gambar'] = null;
            $data['gambar_data'] = base64_encode((string) file_get_contents($berkas->getRealPath()));
            $data['gambar_mime'] = $berkas->getMimeType() ?: 'image/jpeg';
        } elseif ($produk !== null && $request->boolean('hapus_gambar')) {
            if (is_string($produk->gambar) && $produk->gambar !== '' && ! str_starts_with($produk->gambar, 'http')) {
                Storage::disk('public')->delete($produk->gambar);
            }
            $data['gambar'] = null;
            $data['gambar_data'] = null;
            $data['gambar_mime'] = null;
        }

        return $data;
    }
}
