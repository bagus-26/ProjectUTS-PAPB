<?php

namespace App\Services;

use App\Exceptions\ApiException;
use App\Models\Keranjang;
use App\Models\Pesanan;
use App\Models\Produk;
use App\Support\StatusPesanan;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Facades\DB;

class ProdukService
{
    /**
     * Query katalog untuk panel admin: semua menu termasuk yang habis.
     *
     * @return Builder<Produk>
     */
    public function queryDaftar(?string $kategori = null, ?string $cari = null, ?bool $penawaranSpesial = null): Builder
    {
        return Produk::query()
            ->with(['varian' => fn ($query) => $query->where('aktif', true)->orderBy('id')])
            ->withAvg('ulasan as rating_rata_rata', 'rating')
            ->withCount('ulasan as jumlah_ulasan')
            ->when($kategori !== null && $kategori !== '', fn ($query) => $query->where('kategori', $kategori))
            ->when($cari !== null && $cari !== '', fn ($query) => $query->where('nama', 'like', '%'.$cari.'%'))
            ->when($penawaranSpesial !== null, fn ($query) => $query->where('penawaran_spesial', $penawaranSpesial))
            ->orderBy('id');
    }

    /**
     * Query katalog khusus pelanggan: menu habis atau nonaktif disembunyikan.
     *
     * @return Builder<Produk>
     */
    public function queryDaftarPelanggan(?string $kategori = null, ?string $cari = null, ?bool $penawaranSpesial = null): Builder
    {
        return $this->queryDaftar($kategori, $cari, $penawaranSpesial)
            ->where('tersedia', true)
            ->where('stok', '>', 0);
    }

    /**
     * @param  array<string, mixed>  $data
     */
    public function buat(array $data): Produk
    {
        unset($data['hapus_gambar']);
        $data['penawaran_spesial'] = (bool) ($data['penawaran_spesial'] ?? false);

        return Produk::query()->create($data)->load([
            'varian' => fn ($query) => $query->where('aktif', true)->orderBy('id'),
        ]);
    }

    /**
     * @param  array<string, mixed>  $data
     */
    public function ubah(Produk $produk, array $data): Produk
    {
        unset($data['hapus_gambar']);
        if (array_key_exists('penawaran_spesial', $data)) {
            $data['penawaran_spesial'] = (bool) $data['penawaran_spesial'];
        }

        $produk->update($data);

        return $produk->load([
            'varian' => fn ($query) => $query->where('aktif', true)->orderBy('id'),
        ]);
    }

    /**
     * @throws ApiException
     */
    public function hapus(Produk $produk): void
    {
        DB::transaction(function () use ($produk): void {
            $pesananAktif = Pesanan::query()
                ->whereIn('status', StatusPesanan::aktif())
                ->whereHas('detail', fn ($query) => $query->where('produk_id', $produk->id))
                ->exists();

            if ($pesananAktif) {
                throw new ApiException('Produk masih digunakan dalam pesanan aktif.', 409, [
                    'alasan' => 'produk_dipakai_pesanan_aktif',
                    'produk_id' => $produk->id,
                ]);
            }

            Keranjang::query()->where('produk_id', $produk->id)->delete();
            $produk->delete();
        }, 3);
    }
}
