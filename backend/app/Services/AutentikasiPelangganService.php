<?php

namespace App\Services;

use App\Exceptions\ApiException;
use App\Models\Pelanggan;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;

class AutentikasiPelangganService
{
    /**
     * @return array{pelanggan: Pelanggan, token: string}
     */
    public function masukDenganGoogle(string $idToken): array
    {
        $identitas = $this->verifikasiIdTokenGoogle($idToken);

        return DB::transaction(function () use ($identitas): array {
            $pelanggan = Pelanggan::query()
                ->where('google_id', $identitas['sub'])
                ->orWhere('email', $identitas['email'])
                ->first() ?? new Pelanggan;

            $token = Str::random(80);

            $pelanggan->fill([
                'google_id' => $identitas['sub'],
                'nama' => $identitas['name'] ?? $identitas['email'],
                'email' => $identitas['email'],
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
