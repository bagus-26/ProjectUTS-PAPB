<?php

namespace App\Http\Controllers\Admin;

use App\Exceptions\ApiException;
use App\Http\Controllers\Controller;
use App\Models\Produk;
use App\Services\ProdukService;
use App\Support\AturanProduk;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use Illuminate\View\View;

class ProdukController extends Controller
{
    public function index(Request $request, ProdukService $produkService): View
    {
        $kategori = (string) $request->query('kategori', '');
        $cari = trim((string) $request->query('cari', ''));
        $penawaranSpesial = (string) $request->query('penawaran_spesial', '');
        $filterSpesial = match ($penawaranSpesial) {
            '1' => true,
            '0' => false,
            default => null,
        };

        $daftar = $produkService
            ->queryDaftar($kategori, $cari, $filterSpesial)
            ->paginate(12)
            ->withQueryString();

        $kategoriTersedia = Produk::query()
            ->select('kategori')
            ->distinct()
            ->orderBy('kategori')
            ->pluck('kategori')
            ->merge(AturanProduk::kategori())
            ->unique()
            ->values();

        return view('admin.produk.index', [
            'daftar' => $daftar,
            'kategori' => $kategori,
            'cari' => $cari,
            'penawaranSpesial' => $penawaranSpesial,
            'jumlahPenawaranSpesial' => Produk::query()->where('penawaran_spesial', true)->count(),
            'kategoriTersedia' => $kategoriTersedia,
        ]);
    }

    public function create(Request $request): View
    {
        return view('admin.produk.form', [
            'produk' => new Produk([
                'penawaran_spesial' => $request->boolean('penawaran_spesial'),
            ]),
            'kategoriTersedia' => AturanProduk::kategori(),
        ]);
    }

    public function store(Request $request, ProdukService $produkService): RedirectResponse
    {
        $data = $this->siapkanDataProduk($request);
        $produk = $produkService->buat($data);

        return redirect()->route('admin.produk.index')->with(
            'sukses',
            'Menu "'.$produk->nama.'" berhasil ditambahkan.',
        );
    }

    public function edit(Produk $produk): View
    {
        $produk->load(['varian' => fn ($query) => $query->orderBy('id')]);

        return view('admin.produk.form', [
            'produk' => $produk,
            'kategoriTersedia' => AturanProduk::kategori(),
        ]);
    }

    public function update(Request $request, Produk $produk, ProdukService $produkService): RedirectResponse
    {
        $data = $this->siapkanDataProduk($request, $produk);
        $produkService->ubah($produk, $data);

        return redirect()->route('admin.produk.index')->with(
            'sukses',
            'Menu "'.$produk->nama.'" berhasil diperbarui.',
        );
    }

    public function destroy(Produk $produk, ProdukService $produkService): RedirectResponse
    {
        try {
            $produkService->hapus($produk);
        } catch (ApiException $exception) {
            return redirect()->back()->with('galat', $exception->getMessage());
        }

        return redirect()->route('admin.produk.index')->with(
            'sukses',
            'Menu "'.$produk->nama.'" berhasil dihapus.',
        );
    }

    public function ubahStok(Request $request, Produk $produk): RedirectResponse
    {
        $data = $request->validate([
            'stok' => ['required', 'integer', 'min:0', 'max:4294967295'],
            'aksi' => ['nullable', 'string', Rule::in(['tambah', 'kurang', 'set'])],
        ]);

        $stok = match ($data['aksi'] ?? 'set') {
            'tambah' => $produk->stok + 1,
            'kurang' => max(0, $produk->stok - 1),
            default => (int) $data['stok'],
        };

        $produk->update(['stok' => $stok]);

        return redirect()->back()->with(
            'sukses',
            sprintf('Stok "%s" diperbarui menjadi %d.', $produk->nama, $stok),
        );
    }

    public function ubahKetersediaan(Request $request, Produk $produk): RedirectResponse
    {
        $data = $request->validate([
            'tersedia' => ['required', 'boolean'],
        ]);

        $produk->update(['tersedia' => (bool) $data['tersedia']]);

        return redirect()->back()->with(
            'sukses',
            sprintf(
                'Status "%s" diubah menjadi %s.',
                $produk->nama,
                $produk->tersedia ? 'Tersedia' : 'Habis',
            ),
        );
    }

    public function ubahPenawaranSpesial(Request $request, Produk $produk): RedirectResponse
    {
        $data = $request->validate([
            'penawaran_spesial' => ['required', 'boolean'],
        ]);

        $produk->update(['penawaran_spesial' => (bool) $data['penawaran_spesial']]);

        return redirect()->back()->with(
            'sukses',
            sprintf(
                '"%s" %s Box Penawaran Spesial.',
                $produk->nama,
                $produk->penawaran_spesial ? 'ditambahkan ke' : 'dikeluarkan dari',
            ),
        );
    }

    /**
     * Memvalidasi & menyiapkan payload produk (termasuk foto & penawaran spesial).
     *
     * @return array<string, mixed>
     */
    private function siapkanDataProduk(Request $request, ?Produk $produk = null): array
    {
        $data = $request->validate(AturanProduk::rules());
        $data['penawaran_spesial'] = $request->boolean('penawaran_spesial');

        foreach (['label_penawaran', 'teks_penawaran'] as $kolomTeks) {
            if (array_key_exists($kolomTeks, $data)) {
                $bersih = trim((string) ($data[$kolomTeks] ?? ''));
                $data[$kolomTeks] = $bersih === '' ? null : $bersih;
            }
        }

        $diskon = isset($data['diskon_persen']) ? (int) $data['diskon_persen'] : null;
        $data['diskon_persen'] = ($diskon !== null && $diskon > 0) ? $diskon : null;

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
