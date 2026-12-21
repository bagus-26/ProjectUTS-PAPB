<?php

namespace App\Services;

use App\Models\DeviceToken;
use App\Models\Notifikasi;
use App\Models\PengaturanSistem;
use App\Support\TerjemahanNotifikasi;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Pengirim push notification Firebase Cloud Messaging HTTP v1.
 *
 * Service account Google dibaca dari PengaturanSistem DB atau FIREBASE_CREDENTIALS.
 * Bila belum dikonfigurasi, pengiriman dilewati tanpa menggagalkan alur pesanan.
 */
class FcmService
{
    private const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

    public function terkonfigurasi(): bool
    {
        return $this->projectId() !== '' && $this->bacaKredensial() !== null;
    }

    public function projectId(): string
    {
        $dariDb = trim((string) PengaturanSistem::ambil('firebase_project_id', ''));
        if ($dariDb !== '') {
            return $dariDb;
        }

        $dariEnv = trim((string) config('services.firebase.project_id', ''));
        if ($dariEnv !== '') {
            return $dariEnv;
        }

        $kredensial = $this->bacaKredensial();
        if (is_array($kredensial) && is_string($kredensial['project_id'] ?? null) && trim($kredensial['project_id']) !== '') {
            return trim($kredensial['project_id']);
        }

        return '';
    }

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
                ->get(['token', 'locale']);

            if ($tokens->isEmpty()) {
                return;
            }

            $kredensial = $this->bacaKredensial();
            if ($kredensial === null) {
                return;
            }

            $akses = $this->tokenAkses($kredensial);

            if ($akses === null) {
                return;
            }

            $judulInggris = TerjemahanNotifikasi::judul($judul, 'en');
            $pesanInggris = TerjemahanNotifikasi::pesan($pesan, 'en');

            foreach ($tokens as $row) {
                $inggris = (string) ($row->locale ?? 'id') === 'en';
                $this->kirimSatu(
                    (string) $row->token,
                    $akses,
                    $inggris ? $judulInggris : $judul,
                    $inggris ? $pesanInggris : $pesan,
                    $data,
                );
            }
        } catch (Throwable $exception) {
            Log::warning('Push notification FCM dilewati.', [
                'pelanggan_id' => $pelangganId,
                'pesan' => $exception->getMessage(),
            ]);
        }
    }

    /**
     * Mengirim push uji coba dari panel admin ke seluruh perangkat terdaftar.
     *
     * @return array{terkirim: int, gagal: int, pesan: string}
     */
    public function kirimTes(?int $pelangganId = null): array
    {
        $query = DeviceToken::query();
        if ($pelangganId !== null) {
            $query->where('pelanggan_id', $pelangganId);
        }

        $tokens = $query->get(['id', 'pelanggan_id', 'token', 'locale']);

        if ($tokens->isEmpty()) {
            return [
                'terkirim' => 0,
                'gagal' => 0,
                'pesan' => 'Belum ada perangkat Android yang mendaftarkan token FCM. Login terlebih dahulu di APK.',
            ];
        }

        // Catat di tabel notifikasi juga agar pelanggan menerima di halaman lonceng maupun polling fallback.
        foreach ($tokens->pluck('pelanggan_id')->unique() as $pid) {
            Notifikasi::query()->create([
                'user_id' => (int) $pid,
                'judul' => 'Tes Push Notifikasi MakanYuk!',
                'pesan' => 'Jika notifikasi ini muncul di bilah atas HP Android kamu, koneksi Firebase FCM sudah aktif.',
                'tipe' => 'umum',
                'data' => ['tipe' => 'umum'],
            ]);
        }

        if (! $this->terkonfigurasi()) {
            return [
                'terkirim' => 0,
                'gagal' => $tokens->count(),
                'pesan' => 'Kredensial Firebase Service Account belum diisi. Notifikasi tersimpan di DB, silakan unggah JSON service account terlebih dahulu.',
            ];
        }

        $kredensial = $this->bacaKredensial();
        $akses = $kredensial !== null ? $this->tokenAkses($kredensial) : null;

        if ($akses === null) {
            return [
                'terkirim' => 0,
                'gagal' => $tokens->count(),
                'pesan' => 'Gagal mendapatkan access token OAuth dari Google Firebase. Periksa isi Service Account JSON.',
            ];
        }

        $terkirim = 0;
        $gagal = 0;

        foreach ($tokens as $row) {
            $locale = (string) ($row->locale ?? 'id');
            $sukses = $this->kirimSatu(
                (string) $row->token,
                $akses,
                TerjemahanNotifikasi::judul('Tes Push Notifikasi MakanYuk!', $locale),
                TerjemahanNotifikasi::pesan(
                    'Koneksi Firebase FCM Android berhasil mengirim notifikasi ke perangkatmu.',
                    $locale,
                ),
                ['tipe' => 'umum'],
            );
            if ($sukses) {
                $terkirim++;
            } else {
                $gagal++;
            }
        }

        return [
            'terkirim' => $terkirim,
            'gagal' => $gagal,
            'pesan' => sprintf('Tes push selesai: %d terkirim, %d gagal.', $terkirim, $gagal),
        ];
    }

    /**
     * @return array<string, mixed>|null
     */
    public function bacaKredensial(): ?array
    {
        $jsonDb = PengaturanSistem::ambil('firebase_service_account_json');
        if (is_string($jsonDb) && trim($jsonDb) !== '') {
            $isi = trim($jsonDb);
            if (! str_starts_with($isi, '{')) {
                try {
                    $isi = Crypt::decryptString($isi);
                } catch (Throwable) {
                    $isi = '';
                }
            }
            $parsed = $isi !== '' ? json_decode($isi, true) : null;
            if (is_array($parsed) && is_string($parsed['client_email'] ?? null) && is_string($parsed['private_key'] ?? null)) {
                return $parsed;
            }
        }

        $path = (string) config('services.firebase.credentials');
        if ($path !== '' && is_file($path)) {
            $parsed = json_decode((string) file_get_contents($path), true);
            if (is_array($parsed) && is_string($parsed['client_email'] ?? null) && is_string($parsed['private_key'] ?? null)) {
                return $parsed;
            }
        }

        return null;
    }

    /**
     * @param  array<string, mixed>  $kredensial
     */
    private function tokenAkses(array $kredensial): ?string
    {
        $email = (string) ($kredensial['client_email'] ?? '');
        $kunci = 'fcm:akses:'.sha1($this->projectId().'|'.$email);

        $tersimpan = Cache::get($kunci);

        if (is_string($tersimpan) && $tersimpan !== '') {
            return $tersimpan;
        }

        $token = $this->mintaTokenAkses($kredensial);

        if ($token !== null) {
            // Token Google berlaku 1 jam; perbarui lebih awal agar aman.
            Cache::put($kunci, $token, now()->addMinutes(50));
        }

        return $token;
    }

    /**
     * @param  array<string, mixed>  $kredensial
     */
    private function mintaTokenAkses(array $kredensial): ?string
    {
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
    ): bool {
        $project = $this->projectId();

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
                        'notification' => [
                            'channel_id' => 'makanyuk_notifikasi_utama',
                            'sound' => 'default',
                            'default_vibrate_timings' => true,
                            'notification_priority' => 'PRIORITY_MAX',
                            'visibility' => 'PUBLIC',
                            'click_action' => 'FLUTTER_NOTIFICATION_CLICK',
                        ],
                    ],
                ],
            ]);

        if ($respons->successful()) {
            return true;
        }

        // Token lama/uninstalled: hapus agar tidak dicoba selamanya.
        if ($respons->status() === 404 || str_contains($respons->body(), 'UNREGISTERED')) {
            DeviceToken::query()->where('token', $token)->delete();

            return false;
        }

        Log::warning('FCM menolak pengiriman notifikasi.', [
            'status' => $respons->status(),
        ]);

        return false;
    }

    private function base64Url(string $nilai): string
    {
        return rtrim(strtr(base64_encode($nilai), '+/', '-_'), '=');
    }
}
