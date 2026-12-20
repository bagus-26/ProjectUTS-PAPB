<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Kurir extends Model
{
    protected $table = 'kurir';

    protected $fillable = [
        'nama',
        'wilayah',
        'patokan_nama',
        'patokan_latitude',
        'patokan_longitude',
        'jarak_min_km',
        'jarak_maks_km',
        'tarif',
        'aktif',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'patokan_latitude' => 'float',
            'patokan_longitude' => 'float',
            'jarak_min_km' => 'float',
            'jarak_maks_km' => 'float',
            'tarif' => 'integer',
            'aktif' => 'boolean',
        ];
    }

    /**
     * @return HasMany<Pesanan, $this>
     */
    public function pesanan(): HasMany
    {
        return $this->hasMany(Pesanan::class);
    }
}
