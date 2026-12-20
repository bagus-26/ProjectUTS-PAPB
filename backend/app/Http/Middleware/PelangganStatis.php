<?php

namespace App\Http\Middleware;

use App\Models\Pelanggan;
use App\Support\JwtToken;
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
        // Route pengelolaan produk di API hanya untuk admin panel web.
        // Admin yang sudah terautentikasi lewat guard web dilewatkan ke
        // middleware `admin` pada route; pelanggan tetap ditolak 403.
        if ($this->ruteAdminProduk($request) && $request->user()?->is_admin) {
            return $next($request);
        }

        // Endpoint publik: webhook payment gateway, autentikasi, dan foto ulasan produk.
        if ($request->is('api/xendit/callback')
            || $request->is('api/webhooks/payment')
            || $request->is('api/auth/google')
            || $request->is('api/auth/login')
            || $request->is('api/auth/register')
            || $request->is('api/auth/forgot-password')
            || $request->is('api/auth/reset-password')
            || ($request->isMethod('GET') && ($request->is('api/toko') || $request->is('api/ulasan/*/foto') || $request->is('api/ulasan/*/video')))) {
            return $next($request);
        }

        $token = $request->bearerToken();

        if ($token === null || $token === '') {
            return ResponsApi::gagal('Akses ditolak. Token pelanggan tidak valid.', 401);
        }

        $pelanggan = null;

        if (substr_count($token, '.') === 2) {
            // Verifikasi stateless JWT lintas server (Server 2 & Server 3).
            $payload = JwtToken::verifikasi($token);

            if ($payload === null) {
                return ResponsApi::gagal('Akses ditolak. Token JWT tidak valid atau kedaluwarsa.', 401);
            }

            $pelanggan = Pelanggan::query()->find((int) $payload['sub']);

            if ($pelanggan !== null
                && $pelanggan->token_expires_at !== null
                && $pelanggan->token_expires_at->isPast()) {
                return ResponsApi::gagal('Sesi Anda telah kedaluwarsa. Silakan login kembali.', 401);
            }
        } else {
            // Kompatibilitas token acak lama / seeder.
            $pelanggan = Pelanggan::query()
                ->where('token', hash('sha256', $token))
                ->first();

            if ($pelanggan !== null && $pelanggan->token_expires_at !== null && $pelanggan->token_expires_at->isPast()) {
                return ResponsApi::gagal('Sesi Anda telah kedaluwarsa. Silakan login kembali.', 401);
            }
        }

        if ($pelanggan === null) {
            return ResponsApi::gagal('Akses ditolak. Token pelanggan tidak valid.', 401);
        }

        $request->attributes->set('pelanggan_id', $pelanggan->id);
        $request->attributes->set('pelanggan', $pelanggan);

        return $next($request);
    }

    private function ruteAdminProduk(Request $request): bool
    {
        if ($request->is('api/admin/menus') || $request->is('api/admin/menus/*/stock')) {
            return true;
        }

        if ($request->is('api/produk') && $request->isMethod('post')) {
            return true;
        }

        return $request->is('api/produk/*')
            && in_array($request->method(), ['PUT', 'PATCH', 'DELETE'], true);
    }
}
