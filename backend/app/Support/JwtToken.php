<?php

namespace App\Support;

use App\Models\Pelanggan;
use Illuminate\Support\Str;

/**
 * Penerbitan dan verifikasi Stateless JWT (HS256 / RFC 7519) lintas server.
 *
 * Memakai secret bersama (`config('jwt.secret')`) sehingga token yang dibuat oleh
 * Server 2 otomatis valid diverifikasi di Server 3 tanpa shared file/session.
 */
class JwtToken
{
    public static function terbitkan(Pelanggan $pelanggan, ?int $ttlHari = null): string
    {
        $ttl = max(1, $ttlHari ?? (int) config('jwt.ttl_days', 30));
        $sekarang = time();

        $header = self::base64UrlEncode((string) json_encode([
            'alg' => 'HS256',
            'typ' => 'JWT',
        ], JSON_UNESCAPED_SLASHES));

        $payload = self::base64UrlEncode((string) json_encode([
            'iss' => (string) config('jwt.issuer', 'https://artandyo.cloud'),
            'sub' => (int) $pelanggan->id,
            'email' => $pelanggan->email,
            'nama' => $pelanggan->nama,
            'iat' => $sekarang,
            'exp' => $sekarang + ($ttl * 86400),
            'jti' => (string) Str::uuid(),
        ], JSON_UNESCAPED_SLASHES));

        $tandaTangan = self::base64UrlEncode(
            hash_hmac('sha256', $header.'.'.$payload, self::secret(), true),
        );

        return $header.'.'.$payload.'.'.$tandaTangan;
    }

    /**
     * Memverifikasi format, algoritma, signature HS256, dan masa berlaku JWT.
     *
     * @return array<string, mixed>|null
     */
    public static function verifikasi(string $token): ?array
    {
        $bagian = explode('.', trim($token));
        if (count($bagian) !== 3) {
            return null;
        }

        [$headerB64, $payloadB64, $sigB64] = $bagian;
        if ($headerB64 === '' || $payloadB64 === '' || $sigB64 === '') {
            return null;
        }

        $headerJson = self::base64UrlDecode($headerB64);
        $payloadJson = self::base64UrlDecode($payloadB64);
        $sigDiberikan = self::base64UrlDecode($sigB64);

        if ($headerJson === null || $payloadJson === null || $sigDiberikan === null) {
            return null;
        }

        $header = json_decode($headerJson, true);
        $payload = json_decode($payloadJson, true);

        if (! is_array($header) || ! is_array($payload)) {
            return null;
        }

        if (($header['alg'] ?? null) !== 'HS256') {
            return null;
        }

        $sigDiharapkan = hash_hmac('sha256', $headerB64.'.'.$payloadB64, self::secret(), true);
        if (! hash_equals($sigDiharapkan, $sigDiberikan)) {
            return null;
        }

        $exp = $payload['exp'] ?? null;
        if (! is_int($exp) && ! is_float($exp)) {
            return null;
        }

        if ((int) $exp <= time()) {
            return null;
        }

        if (empty($payload['sub'])) {
            return null;
        }

        return $payload;
    }

    private static function secret(): string
    {
        $kunci = trim((string) config('jwt.secret', ''));
        if ($kunci !== '') {
            return $kunci;
        }

        $appKey = trim((string) config('app.key', ''));
        if ($appKey !== '') {
            return $appKey;
        }

        throw new \RuntimeException('JWT_SECRET atau APP_KEY belum dikonfigurasi.');
    }

    private static function base64UrlEncode(string $data): string
    {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }

    private static function base64UrlDecode(string $data): ?string
    {
        $padded = strtr($data, '-_', '+/');
        $sisa = strlen($padded) % 4;
        if ($sisa !== 0) {
            $padded .= str_repeat('=', 4 - $sisa);
        }

        $decoded = base64_decode($padded, true);

        return $decoded === false ? null : $decoded;
    }
}
