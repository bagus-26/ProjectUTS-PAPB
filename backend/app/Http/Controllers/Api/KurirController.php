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
            'tujuan' => ['nullable', 'string', 'max:255'],
        ]);

        $latitude = isset($valid['latitude']) ? (float) $valid['latitude'] : null;
        $longitude = isset($valid['longitude']) ? (float) $valid['longitude'] : null;
        $tujuan = isset($valid['tujuan']) ? trim((string) $valid['tujuan']) : null;

        $daftarKurir = Kurir::query()
            ->where('aktif', true)
            ->orderBy('tarif')
            ->orderBy('id')
            ->get([
                'id',
                'nama',
                'wilayah',
                'patokan_nama',
                'patokan_latitude',
                'patokan_longitude',
                'jarak_min_km',
                'jarak_maks_km',
                'tarif',
                'aktif',
            ]);

        $hitung = $ongkirJarak->hitung($latitude, $longitude);
        $luarKota = $ongkirJarak->apakahLuarKota($latitude, $longitude, $tujuan);
        $disarankanId = ($hitung !== null || $luarKota)
            ? $ongkirJarak->kurirDisarankanId(
                $daftarKurir,
                $hitung['jarak_km'] ?? null,
                $luarKota,
                $tujuan,
                $latitude,
                $longitude,
            )
            : null;

        $data = $daftarKurir->map(function (Kurir $kurir) use ($ongkirJarak, $latitude, $longitude, $tujuan, $disarankanId): array {
            $evaluasi = $ongkirJarak->evaluasiKurir($kurir, $latitude, $longitude, $tujuan);
            $patokan = $ongkirJarak->koordinatPatokan($kurir);
            $ongkirKurir = $ongkirJarak->ongkosKirimUntukKurir($kurir, $latitude, $longitude);

            return [
                'id' => $kurir->id,
                'nama' => $kurir->nama,
                'wilayah' => $kurir->wilayah,
                'patokan_nama' => $patokan['nama'],
                'patokan_latitude' => $patokan['latitude'],
                'patokan_longitude' => $patokan['longitude'],
                'jarak_min_km' => $kurir->jarak_min_km !== null ? (float) $kurir->jarak_min_km : 0.0,
                'jarak_maks_km' => $kurir->jarak_maks_km !== null ? (float) $kurir->jarak_maks_km : null,
                'label_patokan_jarak' => $ongkirJarak->labelPatokanJarak($kurir),
                'tarif' => $kurir->tarif,
                'aktif' => (bool) $kurir->aktif,
                'tersedia' => $evaluasi['tersedia'],
                'alasan_tidak_tersedia' => $evaluasi['alasan_tidak_tersedia'],
                'luar_kota' => $evaluasi['luar_kota'],
                'jarak_km' => $evaluasi['jarak_km'],
                'ongkos_kirim' => $ongkirKurir ?? $kurir->tarif,
                'disarankan' => $evaluasi['tersedia'] && $disarankanId !== null && $kurir->id === $disarankanId,
            ];
        })->values();

        return ResponsApi::sukses($data, 'Daftar kurir berhasil diambil');
    }
}
