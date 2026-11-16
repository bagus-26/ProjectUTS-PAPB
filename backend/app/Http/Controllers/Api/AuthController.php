<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Pelanggan;
use App\Services\AutentikasiPelangganService;
use App\Support\ResponsApi;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AuthController extends Controller
{
    public function __construct(
        private readonly AutentikasiPelangganService $autentikasiService,
    ) {}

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
            'avatar' => $pelanggan->avatar,
        ];
    }
}
