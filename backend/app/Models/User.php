<?php

namespace App\Models;

// use Illuminate\Contracts\Auth\MustVerifyEmail;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;

class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    use HasFactory, Notifiable;

    // Hak istimewa (`is_admin`, `role`, `kurir_id`, `aktif`) sengaja tidak
    // masuk `$fillable` agar tidak rentan mass-assignment; atur via `forceFill()`.
    protected $fillable = ['name', 'email', 'phone', 'password'];

    protected $hidden = ['password', 'remember_token'];

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'is_admin' => 'boolean',
            'aktif' => 'boolean',
        ];
    }

    public function apakahAdmin(): bool
    {
        return (bool) $this->is_admin;
    }

    public function apakahKurir(): bool
    {
        return $this->aktif !== false && ($this->role === 'kurir' || (bool) $this->is_admin);
    }

    /**
     * Zona/patokan utama tempat petugas kurir bertugas.
     *
     * @return BelongsTo<Kurir, $this>
     */
    public function kurirZona(): BelongsTo
    {
        return $this->belongsTo(Kurir::class, 'kurir_id');
    }

    /**
     * Daftar pesanan yang ditugaskan ke petugas kurir ini.
     *
     * @return HasMany<Pesanan, $this>
     */
    public function pesananDiantar(): HasMany
    {
        return $this->hasMany(Pesanan::class, 'kurir_user_id');
    }
}
