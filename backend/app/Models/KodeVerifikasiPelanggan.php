<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class KodeVerifikasiPelanggan extends Model
{
    protected $table = 'pelanggan_kode_verifikasi';

    protected $fillable = [
        'pelanggan_id',
        'tipe',
        'tujuan',
        'kode_hash',
        'expires_at',
        'used_at',
    ];

    protected $hidden = ['kode_hash'];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'expires_at' => 'datetime',
            'used_at' => 'datetime',
        ];
    }

    /**
     * @return BelongsTo<Pelanggan, $this>
     */
    public function pelanggan(): BelongsTo
    {
        return $this->belongsTo(Pelanggan::class);
    }
}
