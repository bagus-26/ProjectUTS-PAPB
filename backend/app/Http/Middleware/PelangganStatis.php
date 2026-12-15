<?php

namespace App\Http\Middleware;

use App\Models\Pelanggan;
use App\Support\ResponsApi;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class PelangganStatis
{
    /**
     * @param  Closure(Request): (Response)  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        // Endpoint publik: webhook Xendit dan autentikasi pelanggan.
        if ($request->is('api/xendit/callback')
            || $request->is('api/auth/google')
            || $request->is('api/auth/login')
            || $request->is('api/auth/register')
            || $request->is('api/auth/forgot-password')
            || $request->is('api/auth/reset-password')) {
            return $next($request);
        }

        $token = $request->bearerToken();

        if ($token === null || $token === '') {
            return ResponsApi::gagal('Akses ditolak. Token pelanggan tidak valid.', 401);
        }

        // Token acak disimpan sebagai hash SHA-256, bukan plaintext.
        $pelanggan = Pelanggan::query()
            ->where('token', hash('sha256', $token))
            ->first();

        if ($pelanggan === null) {
            return ResponsApi::gagal('Akses ditolak. Token pelanggan tidak valid.', 401);
        }

        if ($pelanggan->token_expires_at !== null && $pelanggan->token_expires_at->isPast()) {
            return ResponsApi::gagal('Sesi Anda telah kedaluwarsa. Silakan login kembali.', 401);
        }

        $request->attributes->set('pelanggan_id', $pelanggan->id);
        $request->attributes->set('pelanggan', $pelanggan);

        return $next($request);
    }
}
