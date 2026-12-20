<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class UlasanProduk extends Model
{
    protected $table = 'ulasan_produk';

    protected $fillable = [
        'pelanggan_id',
        'produk_id',
        'pesanan_id',
        'rating',
        'komentar',
        'foto',
        'foto_mime',
        'video',
        'video_mime',
    ];

    protected $hidden = ['foto', 'video'];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'rating' => 'integer',
        ];
    }

    /**
     * URL penuh foto ulasan bila pelanggan melampirkan foto.
     */
    protected function fotoUrl(): Attribute
    {
        return Attribute::make(
            get: fn (): ?string => ($this->foto === null || $this->foto === '')
                ? null
                : url('/api/ulasan/'.$this->id.'/foto').'?v='.($this->updated_at?->timestamp ?? 1),
        );
    }

    /**
     * URL penuh video ulasan bila pelanggan melampirkan video.
     */
    protected function videoUrl(): Attribute
    {
        return Attribute::make(
            get: fn (): ?string => ($this->video === null || $this->video === '')
                ? null
                : url('/api/ulasan/'.$this->id.'/video').'?v='.($this->updated_at?->timestamp ?? 1),
        );
    }

    /**
     * @return BelongsTo<Pelanggan, $this>
     */
    public function pelanggan(): BelongsTo
    {
        return $this->belongsTo(Pelanggan::class);
    }

    /**
     * @return BelongsTo<Produk, $this>
     */
    public function produk(): BelongsTo
    {
        return $this->belongsTo(Produk::class);
    }

    /**
     * @return BelongsTo<Pesanan, $this>
     */
    public function pesanan(): BelongsTo
    {
        return $this->belongsTo(Pesanan::class);
    }
}
