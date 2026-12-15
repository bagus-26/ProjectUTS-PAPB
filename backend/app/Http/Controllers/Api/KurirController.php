<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Kurir;
use App\Services\OngkirJarakService;
use App\Support\ResponsApi;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class KurirController extends Controller
{
    public function index(Request $request, OngkirJarakService $ongkirJarak): JsonResponse
    {
        $valid = $request->validate([
            'latitude' => ['nullable', 'numeric', 'between:-90,90'],
            'longitude' => ['nullable', 'numeric', 'between:-180,180'],
        ]);

        $latitude = isset($valid['latitude']) ? (float) $valid['latitude'] : null;
        $longitude = isset($valid['longitude']) ? (float) $valid['longitude'] : null;

        $daftarKurir = Kurir::query()
            ->where('aktif', true)
            ->orderBy('tarif')
            ->orderBy('id')
            ->get(['id', 'nama', 'wilayah', 'tarif', 'aktif']);

        $hitung = $ongkirJarak->hitung($latitude, $longitude);
        $disarankanId = $hitung !== null
            ? $ongkirJarak->kurirDisarankanId($daftarKurir, $hitung['jarak_km'])
            : null;

        $data = $daftarKurir->map(fn (Kurir $kurir): array => [
            'id' => $kurir->id,
            'nama' => $kurir->nama,
            'wilayah' => $kurir->wilayah,
            'tarif' => $kurir->tarif,
            'aktif' => (bool) $kurir->aktif,
            'jarak_km' => $hitung['jarak_km'] ?? null,
            'ongkos_kirim' => $hitung['ongkos_kirim'] ?? $kurir->tarif,
            'disarankan' => $disarankanId !== null && $kurir->id === $disarankanId,
        ])->values();

        return ResponsApi::sukses($data, 'Daftar kurir berhasil diambil');
    }
}
