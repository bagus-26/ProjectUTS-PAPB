<?php

namespace App\Http\Middleware;

use App\Models\Pelanggan;
use App\Support\JwtToken;
use App\Support\ResponsApi;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

class PelangganStatis
{
    /**
     * @param  Closure(Request): (Response)  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        // Route pengelolaan produk di API hanya untuk admin panel web.
        if ($this->ruteAdminProduk($request) && $request->user()?->is_admin) {
            return $next($request);
        }

        // Endpoint publik: webhook payment gateway, autentikasi, jam toko, dan media publik.
        if ($request->is('api/xendit/callback')
            || $request->is('api/webhooks/payment')
            || $request->is('api/v1/webhooks/xendit')
            || $request->is('api/auth/google')
            || $request->is('api/auth/login')
            || $request->is('api/auth/register')
            || $request->is('api/auth/forgot-password')
            || $request->is('api/auth/reset-password')
            || ($request->isMethod('GET') && (
                $request->is('api/toko')
                || $request->is('api/produk/*/gambar')
                || $request->is('api/ulasan/*/foto')
                || $request->is('api/ulasan/*/video')
            ))) {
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

            $pelangganId = (int) $payload['sub'];
            $pelanggan = $this->cariPelangganDenganFailover($pelangganId, $payload, $request);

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

    /**
     * Membaca pelanggan dari DB baca lokal (Server 3 saat failover); bila replika
     * sempat tertinggal tepat setelah registrasi, coba DB tulis secara aman
     * tanpa membuat request GET crash saat server master mati.
     *
     * @param  array<string, mixed>  $payload
     */
    private function cariPelangganDenganFailover(int $pelangganId, array $payload, Request $request): ?Pelanggan
    {
        $pelanggan = null;

        try {
            $pelanggan = Pelanggan::query()->find($pelangganId);
        } catch (Throwable) {
            $pelanggan = null;
        }

        if ($pelanggan !== null) {
            return $pelanggan;
        }

        try {
            $pelanggan = Pelanggan::onWriteConnection()->find($pelangganId);
            if ($pelanggan !== null) {
                return $pelanggan;
            }
        } catch (Throwable) {
            // Server master mati / unreachable saat failover ke replika:
            // pada request baca (GET/HEAD), token JWT bertanda tangan tetap sah.
            if (in_array($request->method(), ['GET', 'HEAD'], true)) {
                $sementara = new Pelanggan;
                $sementara->forceFill([
                    'id' => $pelangganId,
                    'nama' => (string) ($payload['nama'] ?? 'Pelanggan'),
                    'email' => (string) ($payload['email'] ?? ''),
                ]);
                $sementara->exists = true;

                return $sementara;
            }
        }

        return null;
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
