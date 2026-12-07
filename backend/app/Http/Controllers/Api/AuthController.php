<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Pelanggan;
use App\Services\AutentikasiPelangganService;
use App\Support\ResponsApi;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class AuthController extends Controller
{
    public function __construct(
        private readonly AutentikasiPelangganService $autentikasiService,
    ) {}

    public function daftar(Request $request): JsonResponse
    {
        if (is_string($request->input('email'))) {
            $request->merge([
                'email' => Str::lower(trim($request->input('email'))),
            ]);
        }

        if (is_string($request->input('username'))) {
            $request->merge([
                'username' => Str::lower(trim($request->input('username'))),
            ]);
        }

        $validated = $request->validate([
            'nama' => ['required', 'string', 'min:3', 'max:100'],
            'username' => ['nullable', 'string', 'min:3', 'max:60', Rule::unique('pelanggan', 'username')],
            'email' => ['required', 'string', 'email', 'max:120', Rule::unique('pelanggan', 'email')],
            'phone' => ['required', 'string', 'min:8', 'max:30'],
            'password' => ['required', 'string', 'min:6', 'max:100'],
        ], [
            'nama.required' => 'Nama lengkap wajib diisi.',
            'nama.min' => 'Nama lengkap minimal 3 karakter.',
            'email.required' => 'Email wajib diisi.',
            'email.email' => 'Format email tidak valid.',
            'email.unique' => 'Email sudah terdaftar. Silakan login atau masuk dengan Google.',
            'phone.required' => 'Nomor handphone wajib diisi.',
            'phone.min' => 'Nomor handphone minimal 8 karakter.',
            'password.required' => 'Password wajib diisi.',
            'password.min' => 'Password minimal 6 karakter.',
        ]);

        $hasil = $this->autentikasiService->daftar($validated);

        return ResponsApi::sukses([
            'token' => $hasil['token'],
            'pengguna' => $this->dataProfil($hasil['pelanggan']),
        ], 'Akun berhasil didaftarkan', 201);
    }

    public function masuk(Request $request): JsonResponse
    {
        if (! $request->filled('identitas')) {
            $fallback = $request->input('email') ?? $request->input('username');
            if (is_string($fallback) && trim($fallback) !== '') {
                $request->merge(['identitas' => $fallback]);
            }
        }

        $validated = $request->validate([
            'identitas' => ['required', 'string', 'max:120'],
            'password' => ['required', 'string', 'max:100'],
        ], [
            'identitas.required' => 'Username atau email wajib diisi.',
            'password.required' => 'Password wajib diisi.',
        ]);

        $hasil = $this->autentikasiService->masukDenganKredensial(
            $validated['identitas'],
            $validated['password'],
        );

        return ResponsApi::sukses([
            'token' => $hasil['token'],
            'pengguna' => $this->dataProfil($hasil['pelanggan']),
        ], 'Berhasil masuk');
    }

    public function masukDenganGoogle(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'id_token' => ['required', 'string', 'max:4096'],
        ]);

        $hasil = $this->autentikasiService->masukDenganGoogle($validated['id_token']);

        return ResponsApi::sukses([
            'token' => $hasil['token'],
            'pengguna' => $this->dataProfil($hasil['pelanggan']),
        ], 'Berhasil masuk dengan Google');
    }

    public function profil(Request $request): JsonResponse
    {
        return ResponsApi::sukses(
            $this->dataProfil($request->attributes->get('pelanggan')),
            'Profil berhasil diambil',
        );
    }

    public function keluar(Request $request): JsonResponse
    {
        $this->autentikasiService->cabutToken($request->attributes->get('pelanggan'));

        return ResponsApi::sukses(null, 'Berhasil keluar');
    }

    /**
     * @return array<string, mixed>
     */
    private function dataProfil(Pelanggan $pelanggan): array
    {
        return [
            'id' => $pelanggan->id,
            'nama' => $pelanggan->nama,
            'email' => $pelanggan->email,
            'phone' => $pelanggan->phone,
            'avatar' => $pelanggan->avatar,
        ];
    }
}
