<?php

namespace App\Services;

use App\Exceptions\ApiException;
use App\Models\KodeVerifikasiPelanggan;
use App\Models\Notifikasi;
use App\Models\Pelanggan;
use App\Support\JwtToken;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Str;

class AutentikasiPelangganService
{
    private const MAKS_PERCOBAAN_LOGIN = 5;

    private const MENIT_KUNCI_AKUN = 15;

    private const HARI_MASA_BERLAKU_TOKEN = 30;

    private const MENIT_KEDALUWARSA_OTP = 15;

    /**
     * Mendaftarkan pelanggan baru dengan email, nomor handphone, dan password.
     *
     * @param  array{nama: string, email: string, phone: string, password: string, username?: string|null}  $data
     * @return array{pelanggan: Pelanggan, token: string}
     */
    public function daftar(array $data): array
    {
        return DB::transaction(function () use ($data): array {
            $username = isset($data['username']) && trim($data['username']) !== ''
                ? trim($data['username'])
                : null;

            $pelanggan = new Pelanggan;
            $pelanggan->fill([
                'nama' => trim($data['nama']),
                'username' => $username,
                'email' => Str::lower(trim($data['email'])),
                'phone' => trim($data['phone']),
                'password' => $data['password'],
                'token' => hash('sha256', Str::random(80)),
                'token_expires_at' => now()->addDays(self::HARI_MASA_BERLAKU_TOKEN),
                'failed_login_attempts' => 0,
            ])->save();

            $token = JwtToken::terbitkan($pelanggan, self::HARI_MASA_BERLAKU_TOKEN);
            $pelanggan->forceFill(['token' => hash('sha256', $token)])->save();

            return ['pelanggan' => $pelanggan, 'token' => $token];
        });
    }

    /**
     * Masuk menggunakan username / email beserta password.
     *
     * @return array{pelanggan: Pelanggan, token: string}
     */
    public function masukDenganKredensial(string $identitas, string $password): array
    {
        $kunciKecil = Str::lower(trim($identitas));

        $kandidatList = Pelanggan::query()
            ->where(function ($query) use ($kunciKecil): void {
                $query->whereRaw('LOWER(email) = ?', [$kunciKecil])
                    ->orWhereRaw('LOWER(username) = ?', [$kunciKecil]);
            })
            ->orderBy('id')
            ->get();

        $terkunci = $kandidatList->first(
            fn (Pelanggan $kandidat): bool => $kandidat->locked_until !== null
                && $kandidat->locked_until->isFuture(),
        );

        if ($terkunci !== null) {
            $sisaMenit = max(1, (int) now()->diffInMinutes($terkunci->locked_until, false));
            throw new ApiException(
                "Akun dikunci sementara karena terlalu banyak percobaan gagal. Coba lagi dalam {$sisaMenit} menit.",
                429,
            );
        }

        $pelangganCocok = $kandidatList->first(
            fn (Pelanggan $kandidat): bool => is_string($kandidat->password)
                && $kandidat->password !== ''
                && Hash::check($password, $kandidat->password),
        );

        if ($pelangganCocok === null) {
            $akunGoogle = $kandidatList->first(
                fn (Pelanggan $kandidat): bool => $kandidat->google_id !== null
                    && empty($kandidat->password),
            );

            if ($akunGoogle !== null) {
                throw new ApiException(
                    'Akun ini terdaftar melalui Google. Silakan login dengan Google.',
                    401,
                );
            }

            $kandidatPassword = $kandidatList->first(
                fn (Pelanggan $kandidat): bool => is_string($kandidat->password)
                    && $kandidat->password !== '',
            );

            if ($kandidatPassword !== null) {
                $percobaan = (int) $kandidatPassword->failed_login_attempts + 1;
                $terkunciSampai = $percobaan >= self::MAKS_PERCOBAAN_LOGIN
                    ? now()->addMinutes(self::MENIT_KUNCI_AKUN)
                    : null;

                $kandidatPassword->forceFill([
                    'failed_login_attempts' => $percobaan,
                    'locked_until' => $terkunciSampai,
                ])->save();

                if ($terkunciSampai !== null) {
                    throw new ApiException(
                        sprintf(
                            'Terlalu banyak percobaan login gagal. Akun dikunci selama %d menit.',
                            self::MENIT_KUNCI_AKUN,
                        ),
                        429,
                    );
                }
            }

            throw new ApiException('Username / email atau password salah.', 401);
        }

        return DB::transaction(function () use ($pelangganCocok): array {
            $token = JwtToken::terbitkan($pelangganCocok, self::HARI_MASA_BERLAKU_TOKEN);
            $pelangganCocok->forceFill([
                'token' => hash('sha256', $token),
                'token_expires_at' => now()->addDays(self::HARI_MASA_BERLAKU_TOKEN),
                'failed_login_attempts' => 0,
                'locked_until' => null,
            ])->save();

            return ['pelanggan' => $pelangganCocok, 'token' => $token];
        });
    }

    /**
     * @return array{pelanggan: Pelanggan, token: string}
     */
    public function masukDenganGoogle(string $idToken): array
    {
        $identitas = $this->verifikasiIdTokenGoogle($idToken);
        $email = Str::lower(trim($identitas['email']));

        return DB::transaction(function () use ($identitas, $email): array {
            $pelanggan = Pelanggan::query()
                ->where('google_id', $identitas['sub'])
                ->orWhereRaw('LOWER(email) = ?', [$email])
                ->first() ?? new Pelanggan;

            $pelanggan->fill([
                'google_id' => $identitas['sub'],
                'nama' => $identitas['name'] ?? $email,
                'email' => $email,
                'email_verified_at' => $pelanggan->email_verified_at ?? now(),
                'avatar' => $identitas['picture'] ?? null,
                'token' => hash('sha256', Str::random(80)),
                'token_expires_at' => now()->addDays(self::HARI_MASA_BERLAKU_TOKEN),
                'failed_login_attempts' => 0,
                'locked_until' => null,
            ])->save();

            $token = JwtToken::terbitkan($pelanggan, self::HARI_MASA_BERLAKU_TOKEN);
            $pelanggan->forceFill(['token' => hash('sha256', $token)])->save();

            return ['pelanggan' => $pelanggan, 'token' => $token];
        });
    }

    public function cabutToken(Pelanggan $pelanggan): void
    {
        $pelanggan->forceFill([
            'token' => hash('sha256', Str::random(80)),
            'token_expires_at' => now()->subSecond(),
        ])->save();
    }

    /**
     * Membuat OTP reset password 6 digit dan mengirimkannya melalui email/log.
     */
    public function mintaResetPassword(string $identitas): void
    {
        $kunci = Str::lower(trim($identitas));

        $pelanggan = Pelanggan::query()
            ->whereRaw('LOWER(email) = ?', [$kunci])
            ->orWhereRaw('LOWER(username) = ?', [$kunci])
            ->orWhere('phone', trim($identitas))
            ->first();

        if ($pelanggan === null) {
            return;
        }

        $kode = $this->buatKodeVerifikasi($pelanggan, 'reset_password', $pelanggan->email ?? $pelanggan->phone ?? $kunci);
        $this->kirimKode(
            $pelanggan,
            $kode,
            'Kode Reset Password MakanYuk!',
            "Kode reset password akun MakanYuk! kamu adalah: {$kode}. Berlaku selama 15 menit.",
        );
    }

    /**
     * Memvalidasi OTP reset password, memperbarui password, dan mencabut token lama.
     *
     * @throws ApiException
     */
    public function resetPassword(string $identitas, string $kode, string $passwordBaru): void
    {
        $kunci = Str::lower(trim($identitas));

        $pelanggan = Pelanggan::query()
            ->whereRaw('LOWER(email) = ?', [$kunci])
            ->orWhereRaw('LOWER(username) = ?', [$kunci])
            ->orWhere('phone', trim($identitas))
            ->first();

        if ($pelanggan === null) {
            throw new ApiException('Kode reset tidak valid atau sudah kedaluwarsa.', 422, null, [
                'kode' => ['Kode reset tidak valid atau sudah kedaluwarsa.'],
            ]);
        }

        DB::transaction(function () use ($pelanggan, $kode, $passwordBaru): void {
            $record = KodeVerifikasiPelanggan::query()
                ->where('pelanggan_id', $pelanggan->id)
                ->where('tipe', 'reset_password')
                ->whereNull('used_at')
                ->where('expires_at', '>', now())
                ->orderByDesc('id')
                ->lockForUpdate()
                ->first();

            if ($record === null || ! hash_equals($record->kode_hash, hash('sha256', trim($kode)))) {
                throw new ApiException('Kode reset tidak valid atau sudah kedaluwarsa.', 422, null, [
                    'kode' => ['Kode reset tidak valid atau sudah kedaluwarsa.'],
                ]);
            }

            $record->forceFill(['used_at' => now()])->save();

            $pelanggan->forceFill([
                'password' => $passwordBaru,
                'token' => hash('sha256', Str::random(80)),
                'token_expires_at' => now()->subSecond(),
                'failed_login_attempts' => 0,
                'locked_until' => null,
            ])->save();
        });
    }

    /**
     * Mengirimkan kode OTP 6 digit untuk verifikasi email atau nomor HP pelanggan.
     *
     * @throws ApiException
     */
    public function mintaKodeVerifikasi(Pelanggan $pelanggan, string $saluran): void
    {
        $tujuan = $saluran === 'phone' ? trim((string) $pelanggan->phone) : trim((string) $pelanggan->email);

        if ($tujuan === '') {
            throw new ApiException(
                $saluran === 'phone'
                    ? 'Nomor handphone belum diisi pada profil.'
                    : 'Alamat email belum diisi pada profil.',
                422,
            );
        }

        $kode = $this->buatKodeVerifikasi($pelanggan, 'verifikasi_'.$saluran, $tujuan);
        $label = $saluran === 'phone' ? 'Nomor Handphone' : 'Email';

        $this->kirimKode(
            $pelanggan,
            $kode,
            "Kode Verifikasi {$label} MakanYuk!",
            "Kode verifikasi {$label} kamu adalah: {$kode}. Berlaku selama 15 menit.",
        );
    }

    /**
     * Mengonfirmasi kode OTP verifikasi email atau nomor HP pelanggan.
     *
     * @throws ApiException
     */
    public function konfirmasiVerifikasi(Pelanggan $pelanggan, string $saluran, string $kode): Pelanggan
    {
        DB::transaction(function () use ($pelanggan, $saluran, $kode): void {
            $record = KodeVerifikasiPelanggan::query()
                ->where('pelanggan_id', $pelanggan->id)
                ->where('tipe', 'verifikasi_'.$saluran)
                ->whereNull('used_at')
                ->where('expires_at', '>', now())
                ->orderByDesc('id')
                ->lockForUpdate()
                ->first();

            if ($record === null || ! hash_equals($record->kode_hash, hash('sha256', trim($kode)))) {
                throw new ApiException('Kode verifikasi tidak valid atau sudah kedaluwarsa.', 422, null, [
                    'kode' => ['Kode verifikasi tidak valid atau sudah kedaluwarsa.'],
                ]);
            }

            $record->forceFill(['used_at' => now()])->save();

            $kolom = $saluran === 'phone' ? 'phone_verified_at' : 'email_verified_at';
            $pelanggan->forceFill([$kolom => now()])->save();
        });

        return $pelanggan->refresh();
    }

    private function buatKodeVerifikasi(Pelanggan $pelanggan, string $tipe, string $tujuan): string
    {
        $kode = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);

        KodeVerifikasiPelanggan::query()
            ->where('pelanggan_id', $pelanggan->id)
            ->where('tipe', $tipe)
            ->whereNull('used_at')
            ->update(['used_at' => now()]);

        KodeVerifikasiPelanggan::query()->create([
            'pelanggan_id' => $pelanggan->id,
            'tipe' => $tipe,
            'tujuan' => $tujuan,
            'kode_hash' => hash('sha256', $kode),
            'expires_at' => now()->addMinutes(self::MENIT_KEDALUWARSA_OTP),
        ]);

        return $kode;
    }

    private function kirimKode(Pelanggan $pelanggan, string $kode, string $subjek, string $isi): void
    {
        if (is_string($pelanggan->email) && trim($pelanggan->email) !== '') {
            try {
                Mail::raw($isi, function ($pesan) use ($pelanggan, $subjek): void {
                    $pesan->to($pelanggan->email)->subject($subjek);
                });
            } catch (\Throwable $e) {
                Log::warning('Pengiriman email kode OTP gagal, lanjut ke log/notifikasi.', [
                    'pelanggan_id' => $pelanggan->id,
                    'galat' => $e->getMessage(),
                ]);
            }
        }

        Notifikasi::query()->create([
            'user_id' => $pelanggan->id,
            'judul' => $subjek,
            'pesan' => 'Kode keamanan telah dikirim ke email terdaftar kamu dan berlaku selama 15 menit.',
            'tipe' => 'keamanan',
        ]);

        Log::info('Kode verifikasi/pemulihan dibuat.', [
            'pelanggan_id' => $pelanggan->id,
            'subjek' => $subjek,
            'kode_pratinjau' => app()->environment('local', 'testing') ? $kode : '***',
        ]);
    }

    /**
     * @return array<string, mixed>
     */
    private function verifikasiIdTokenGoogle(string $idToken): array
    {
        $clientId = config('services.google.client_id');

        if (! is_string($clientId) || $clientId === '') {
            throw new ApiException('Login Google belum dikonfigurasi pada server.', 503);
        }

        try {
            $respons = Http::timeout(8)
                ->acceptJson()
                ->get('https://oauth2.googleapis.com/tokeninfo', ['id_token' => $idToken]);
        } catch (ConnectionException) {
            throw new ApiException('Layanan Google tidak dapat dihubungi. Coba lagi.', 503);
        }

        $identitas = $respons->json();

        if (! $respons->successful() || ! is_array($identitas)) {
            throw new ApiException('Token Google tidak valid atau kedaluwarsa.', 401);
        }

        $audienSah = ($identitas['aud'] ?? null) === $clientId;
        $penerbitSah = in_array($identitas['iss'] ?? null, [
            'accounts.google.com',
            'https://accounts.google.com',
        ], true);
        $emailTerverifikasi = filter_var(
            $identitas['email_verified'] ?? false,
            FILTER_VALIDATE_BOOLEAN,
        );

        if (! $audienSah || ! $penerbitSah || ! $emailTerverifikasi
            || empty($identitas['sub']) || empty($identitas['email'])) {
            throw new ApiException('Token Google tidak valid atau kedaluwarsa.', 401);
        }

        return $identitas;
    }
}
