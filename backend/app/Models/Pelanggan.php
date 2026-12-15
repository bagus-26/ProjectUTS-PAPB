<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Facades\Storage;

class Pelanggan extends Model
{
    protected $table = 'pelanggan';

    protected $fillable = [
        'google_id',
        'nama',
        'username',
        'phone',
        'phone_verified_at',
        'email',
        'email_verified_at',
        'password',
        'failed_login_attempts',
        'locked_until',
        'avatar',
        'token',
        'token_expires_at',
        'poin',
    ];

    protected $hidden = ['token', 'password'];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'password' => 'hashed',
            'poin' => 'integer',
            'failed_login_attempts' => 'integer',
            'locked_until' => 'datetime',
            'token_expires_at' => 'datetime',
            'email_verified_at' => 'datetime',
            'phone_verified_at' => 'datetime',
        ];
    }

    /**
     * Foto unggahan disimpan sebagai path relatif; foto Google sudah berupa URL.
     */
    protected function avatar(): Attribute
    {
        return Attribute::make(
            get: fn (?string $nilai): ?string => $nilai === null || $nilai === ''
                ? null
                : (str_starts_with($nilai, 'http') ? $nilai : Storage::disk('public')->url($nilai)),
        );
    }

    /**
     * @return HasMany<Keranjang, $this>
     */
    public function keranjang(): HasMany
    {
        return $this->hasMany(Keranjang::class);
    }

    /**
     * @return HasMany<Pesanan, $this>
     */
    public function pesanan(): HasMany
    {
        return $this->hasMany(Pesanan::class);
    }

    /**
     * @return HasMany<UserVoucher, $this>
     */
    public function vouchers(): HasMany
    {
        return $this->hasMany(UserVoucher::class, 'user_id');
    }

    /**
     * @return HasMany<SupportMessage, $this>
     */
    public function supportMessages(): HasMany
    {
        return $this->hasMany(SupportMessage::class, 'user_id');
    }

    /**
     * @return HasMany<Notifikasi, $this>
     */
    public function notifikasi(): HasMany
    {
        return $this->hasMany(Notifikasi::class, 'user_id');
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
