<?php

namespace App\Support;

use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Http\Request;

class PaginasiApi
{
    public static function diminta(Request $request): bool
    {
        return $request->has('halaman') || $request->has('per_halaman');
    }

    public static function halaman(Request $request): int
    {
        return max(1, (int) $request->query('halaman', 1));
    }

    public static function perHalaman(Request $request, int $default = 15): int
    {
        return min(50, max(1, (int) $request->query('per_halaman', $default)));
    }

    /**
     * @param  LengthAwarePaginator<int, mixed>  $paginator
     * @return array<string, int|bool>
     */
    public static function meta(LengthAwarePaginator $paginator): array
    {
        return [
            'halaman' => $paginator->currentPage(),
            'per_halaman' => $paginator->perPage(),
            'total' => $paginator->total(),
            'total_halaman' => $paginator->lastPage(),
            'ada_halaman_berikutnya' => $paginator->hasMorePages(),
        ];
    }
}
