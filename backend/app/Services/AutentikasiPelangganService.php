<?php

namespace App\Services;

use App\Exceptions\ApiException;
use App\Models\Pelanggan;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;

class AutentikasiPelangganService
{
    /**
     * Mendaftarkan pelanggan baru dengan email, nomor handphone, dan password.
     *
     * @param  array{nama: string, email: string, phone: string, password: string, username?: string|null}  $data
     * @return array{pelanggan: Pelanggan, token: string}
     */
    public function daftar(array $data): array
    {
        return DB::transaction(function () use ($data): array {
            $token = Str::random(80);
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
                'token' => hash('sha256', $token),
            ])->save();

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

            throw new ApiException('Username / email atau password salah.', 401);
        }

        return DB::transaction(function () use ($pelangganCocok): array {
            $token = Str::random(80);
            $pelangganCocok->forceFill(['token' => hash('sha256', $token)])->save();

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

            $token = Str::random(80);

            $pelanggan->fill([
                'google_id' => $identitas['sub'],
                'nama' => $identitas['name'] ?? $email,
                'email' => $email,
                'avatar' => $identitas['picture'] ?? null,
                'token' => hash('sha256', $token),
            ])->save();

            return ['pelanggan' => $pelanggan, 'token' => $token];
        });
    }

    public function cabutToken(Pelanggan $pelanggan): void
    {
        $pelanggan->forceFill(['token' => hash('sha256', Str::random(80))])->save();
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
