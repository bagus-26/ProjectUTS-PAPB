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
     * Kolom aman untuk query daftar produk (menghindari pemuatan blob gambar_data
     * pada daftar panjang agar konsumsi RAM tetap ringan).
     *
     * @var array<int, string>
     */
    private const KOLOM_RINGAN = [
        'id',
        'nama',
        'harga',
        'kategori',
        'stok',
        'tersedia',
        'deskripsi',
        'bisa_pedas',
        'waktu_persiapan_menit',
        'penawaran_spesial',
        'label_penawaran',
        'diskon_persen',
        'teks_penawaran',
        'gambar',
        'gambar_mime',
        'created_at',
        'updated_at',
        'deleted_at',
    ];

    /**
     * Query katalog untuk panel admin: semua menu termasuk yang habis & nonaktif.
     *
     * @return Builder<Produk>
     */
    public function queryDaftar(?string $kategori = null, ?string $cari = null, ?bool $penawaranSpesial = null): Builder
    {
        return Produk::query()
            ->select(self::KOLOM_RINGAN)
            ->with(['varian' => fn ($query) => $query->where('aktif', true)->orderBy('id')])
            ->withAvg('ulasan as rating_rata_rata', 'rating')
            ->withCount('ulasan as jumlah_ulasan')
            ->when($kategori !== null && $kategori !== '', fn ($query) => $query->where('kategori', $kategori))
            ->when($cari !== null && $cari !== '', fn ($query) => $query->where('nama', 'like', '%'.$cari.'%'))
            ->when($penawaranSpesial !== null, fn ($query) => $query->where('penawaran_spesial', $penawaranSpesial))
            ->orderByDesc('penawaran_spesial')
            ->orderByDesc('id');
    }

    /**
     * Query katalog khusus pelanggan: menu nonaktif (`tersedia = false`)
     * disembunyikan, sementara menu aktif yang stoknya habis (`stok <= 0`)
     * tetap ditampilkan di bagian bawah ala Gojek/Grab.
     *
     * @return Builder<Produk>
     */
    public function queryDaftarPelanggan(?string $kategori = null, ?string $cari = null, ?bool $penawaranSpesial = null): Builder
    {
        return Produk::query()
            ->select(self::KOLOM_RINGAN)
            ->with(['varian' => fn ($query) => $query->where('aktif', true)->orderBy('id')])
            ->withAvg('ulasan as rating_rata_rata', 'rating')
            ->withCount('ulasan as jumlah_ulasan')
            ->where('tersedia', true)
            ->when($kategori !== null && $kategori !== '', fn ($query) => $query->where('kategori', $kategori))
            ->when($cari !== null && $cari !== '', fn ($query) => $query->where('nama', 'like', '%'.$cari.'%'))
            ->when($penawaranSpesial !== null, fn ($query) => $query->where('penawaran_spesial', $penawaranSpesial))
            ->orderByRaw('CASE WHEN stok > 0 THEN 0 ELSE 1 END')
            ->orderByDesc('penawaran_spesial')
            ->orderBy('id');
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
