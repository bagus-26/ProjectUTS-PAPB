<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\Schema;
use Throwable;

class PengaturanSistem extends Model
{
    protected $table = 'pengaturan_sistem';

    protected $fillable = ['kunci', 'nilai'];

    public static function ambil(string $kunci, ?string $default = null): ?string
    {
        try {
            if (! Schema::hasTable('pengaturan_sistem')) {
                return $default;
            }

            $nilai = static::query()->where('kunci', $kunci)->value('nilai');

            return $nilai !== null ? (string) $nilai : $default;
        } catch (Throwable) {
            return $default;
        }
    }

    public static function simpan(string $kunci, ?string $nilai): void
    {
        static::query()->updateOrCreate(
            ['kunci' => $kunci],
            ['nilai' => $nilai],
        );
    }
}
