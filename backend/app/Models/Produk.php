<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Support\Facades\Storage;

class Produk extends Model
{
    use SoftDeletes;

    protected $table = 'produk';

    protected $fillable = [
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
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'harga' => 'integer',
            'stok' => 'integer',
            'tersedia' => 'boolean',
            'bisa_pedas' => 'boolean',
            'waktu_persiapan_menit' => 'integer',
            'penawaran_spesial' => 'boolean',
            'diskon_persen' => 'integer',
        ];
    }

    /**
     * URL penuh gambar menu yang diunggah admin (bila ada).
     */
    protected function gambarUrl(): Attribute
    {
        return Attribute::make(
            get: function (): ?string {
                $nilai = $this->gambar;
                if ($nilai === null || $nilai === '') {
                    return null;
                }

                return str_starts_with($nilai, 'http')
                    ? $nilai
                    : Storage::disk('public')->url($nilai);
            },
        );
    }

    /**
     * @return HasMany<VarianProduk, $this>
     */
    public function varian(): HasMany
    {
        return $this->hasMany(VarianProduk::class);
    }

    /**
     * @return HasMany<Keranjang, $this>
     */
    public function keranjang(): HasMany
    {
        return $this->hasMany(Keranjang::class);
    }

    /**
     * @return HasMany<DetailPesanan, $this>
     */
    public function detailPesanan(): HasMany
    {
        return $this->hasMany(DetailPesanan::class);
    }

    /**
     * @return HasMany<FavoritProduk, $this>
     */
    public function favorit(): HasMany
    {
        return $this->hasMany(FavoritProduk::class);
    }

    /**
     * @return HasMany<UlasanProduk, $this>
     */
    public function ulasan(): HasMany
    {
        return $this->hasMany(UlasanProduk::class);
    }
}
