<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class PastikanKurir
{
    /**
     * Memastikan pengguna yang masuk adalah petugas kurir aktif (atau admin).
     *
     * @param  Closure(Request): (Response)  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        if ($user === null || ! $user->apakahKurir()) {
            abort(403, 'Akses portal kurir ditolak.');
        }

        return $next($request);
    }
}
