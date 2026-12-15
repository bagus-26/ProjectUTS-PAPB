<?php

namespace App\Support;

use App\Models\Produk;
use App\Models\VarianProduk;

class FormatProduk
{
    /**
     * @return array<string, mixed>
     */
    public static function item(Produk $produk): array
    {
        $rata = $produk->getAttribute('rating_rata_rata');
        $jumlahUlasan = $produk->getAttribute('jumlah_ulasan');

        return [
            'id' => $produk->id,
            'nama' => $produk->nama,
            'harga' => $produk->harga,
            'kategori' => $produk->kategori,
            'stok' => $produk->stok,
            'tersedia' => $produk->tersedia,
            'deskripsi' => $produk->deskripsi,
            'bisa_pedas' => $produk->bisa_pedas,
            'waktu_persiapan_menit' => $produk->waktu_persiapan_menit,
            'penawaran_spesial' => (bool) $produk->penawaran_spesial,
            'label_penawaran' => $produk->label_penawaran,
            'diskon_persen' => $produk->diskon_persen !== null ? (int) $produk->diskon_persen : null,
            'teks_penawaran' => $produk->teks_penawaran,
            'gambar_url' => $produk->gambar_url,
            'rating_rata_rata' => $rata !== null ? round((float) $rata, 1) : 0.0,
            'jumlah_ulasan' => $jumlahUlasan !== null ? (int) $jumlahUlasan : 0,
            'varian' => $produk->varian->map(fn (VarianProduk $varian): array => [
                'id' => $varian->id,
                'nama' => $varian->nama,
                'tambahan_harga' => $varian->tambahan_harga,
            ])->values(),
        ];
    }
}
