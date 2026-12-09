<?php

namespace App\Services;

use App\Models\DeviceToken;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Pengirim push notification Firebase Cloud Messaging HTTP v1.
 *
 * Service account Google dibaca dari FIREBASE_CREDENTIALS. Bila belum
 * dikonfigurasi, pengiriman dilewati tanpa menggagalkan alur pesanan.
 */
class FcmService
{
    private const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

    public function kirimKePelanggan(
        int $pelangganId,
        string $judul,
        string $pesan,
        array $data = [],
    ): void {
        if (! $this->terkonfigurasi()) {
            return;
        }

        try {
            $tokens = DeviceToken::query()
                ->where('pelanggan_id', $pelangganId)
                ->pluck('token');

            if ($tokens->isEmpty()) {
                return;
            }

            $akses = $this->tokenAkses();

            if ($akses === null) {
                return;
            }

            foreach ($tokens as $token) {
                $this->kirimSatu((string) $token, $akses, $judul, $pesan, $data);
            }
        } catch (Throwable $exception) {
            Log::warning('Push notification FCM dilewati.', [
                'pelanggan_id' => $pelangganId,
                'pesan' => $exception->getMessage(),
            ]);
        }
    }

    private function terkonfigurasi(): bool
    {
        return filled(config('services.firebase.project_id'))
            && is_file((string) config('services.firebase.credentials'));
    }

    private function tokenAkses(): ?string
    {
        $kunci = 'fcm:akses:'.sha1((string) config('services.firebase.credentials'));

        $tersimpan = Cache::get($kunci);

        if (is_string($tersimpan) && $tersimpan !== '') {
            return $tersimpan;
        }

        $token = $this->mintaTokenAkses();

        if ($token !== null) {
            // Token Google berlaku 1 jam; perbarui lebih awal agar aman.
            Cache::put($kunci, $token, now()->addMinutes(50));
        }

        return $token;
    }

    private function mintaTokenAkses(): ?string
    {
        $kredensial = json_decode(
            (string) file_get_contents((string) config('services.firebase.credentials')),
            true,
        );

        if (! is_array($kredensial)) {
            return null;
        }

        $email = $kredensial['client_email'] ?? null;
        $privateKey = $kredensial['private_key'] ?? null;

        if (! is_string($email) || ! is_string($privateKey)) {
            return null;
        }

        $sekarang = time();
        $header = $this->base64Url((string) json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
        $claim = $this->base64Url((string) json_encode([
            'iss' => $email,
            'scope' => self::SCOPE,
            'aud' => 'https://oauth2.googleapis.com/token',
            'iat' => $sekarang,
            'exp' => $sekarang + 3600,
        ]));

        $kunci = openssl_pkey_get_private($privateKey);

        if ($kunci === false || ! openssl_sign($header.'.'.$claim, $tandaTangan, $kunci, OPENSSL_ALGO_SHA256)) {
            return null;
        }

        $respons = Http::asForm()
            ->timeout(10)
            ->post('https://oauth2.googleapis.com/token', [
                'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                'assertion' => $header.'.'.$claim.'.'.$this->base64Url($tandaTangan),
            ]);

        if (! $respons->successful()) {
            Log::warning('Google menolak permintaan access token FCM.', [
                'status' => $respons->status(),
            ]);

            return null;
        }

        $token = $respons->json('access_token');

        return is_string($token) && $token !== '' ? $token : null;
    }

    /**
     * @param  array<string, mixed>  $data
     */
    private function kirimSatu(
        string $token,
        string $akses,
        string $judul,
        string $pesan,
        array $data,
    ): void {
        $project = (string) config('services.firebase.project_id');

        $respons = Http::withToken($akses)
            ->timeout(10)
            ->post("https://fcm.googleapis.com/v1/projects/{$project}/messages:send", [
                'message' => [
                    'token' => $token,
                    'notification' => [
                        'title' => $judul,
                        'body' => $pesan,
                    ],
                    'data' => array_map(static fn ($nilai): string => (string) $nilai, $data),
                    'android' => [
                        'priority' => 'high',
                    ],
                ],
            ]);

        if ($respons->successful()) {
            return;
        }

        // Token lama/uninstalled: hapus agar tidak dicoba selamanya.
        if ($respons->status() === 404 || str_contains($respons->body(), 'UNREGISTERED')) {
            DeviceToken::query()->where('token', $token)->delete();

            return;
        }

        Log::warning('FCM menolak pengiriman notifikasi.', [
            'status' => $respons->status(),
        ]);
    }

    private function base64Url(string $nilai): string
    {
        return rtrim(strtr(base64_encode($nilai), '+/', '-_'), '=');
    }
}
