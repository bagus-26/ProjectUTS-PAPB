<?php

namespace App\Services;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Menghitung rute perjalanan mengikuti jalan melalui layanan OSRM.
 *
 * Hasil disimpan di cache per pasangan koordinat agar perhitungan ongkir dan
 * pelacakan kurir tidak memanggil layanan berulang kali. Kegagalan layanan
 * tidak melempar exception; pemanggil memakai jarak dan polyline cadangan.
 */
class RuteJalanService
{
    /**
     * @return array{jarak_km: float, durasi_menit: int, polyline: list<array{latitude: float, longitude: float}>}|null
     */
    public function rute(
        ?float $latitudeAsal,
        ?float $longitudeAsal,
        ?float $latitudeTujuan,
        ?float $longitudeTujuan,
    ): ?array {
        if (! $this->koordinatValid($latitudeAsal, $longitudeAsal, $latitudeTujuan, $longitudeTujuan)) {
            return null;
        }

        if (! $this->siap()) {
            return null;
        }

        $asal = [
            'latitude' => round($latitudeAsal, 5),
            'longitude' => round($longitudeAsal, 5),
        ];
        $tujuan = [
            'latitude' => round($latitudeTujuan, 5),
            'longitude' => round($longitudeTujuan, 5),
        ];

        $kunci = sprintf(
            'rute-jalan:%s:%s,%s:%s,%s',
            (string) config('rute.profil', 'driving'),
            $asal['latitude'],
            $asal['longitude'],
            $tujuan['latitude'],
            $tujuan['longitude'],
        );

        $tersimpan = Cache::get($kunci);
        if (is_array($tersimpan)) {
            return isset($tersimpan['gagal']) ? null : $tersimpan;
        }

        $hasil = $this->ambilRute($asal, $tujuan);

        if ($hasil === null) {
            Cache::put($kunci, ['gagal' => true], now()->addMinute());

            return null;
        }

        Cache::put(
            $kunci,
            $hasil,
            now()->addMinutes(max(1, (int) config('rute.cache_minutes', 10))),
        );

        return $hasil;
    }

    public function siap(): bool
    {
        if (! config('rute.aktif', true)) {
            return false;
        }

        if (app()->runningUnitTests() && ! config('rute.izinkan_saat_test', false)) {
            return false;
        }

        return trim((string) config('rute.base_url')) !== '';
    }

    private function koordinatValid(
        ?float $latitudeAsal,
        ?float $longitudeAsal,
        ?float $latitudeTujuan,
        ?float $longitudeTujuan,
    ): bool {
        if ($latitudeAsal === null || $longitudeAsal === null || $latitudeTujuan === null || $longitudeTujuan === null) {
            return false;
        }

        foreach ([$latitudeAsal, $longitudeAsal, $latitudeTujuan, $longitudeTujuan] as $nilai) {
            if (! is_finite($nilai)) {
                return false;
            }
        }

        return abs($latitudeAsal) <= 90
            && abs($latitudeTujuan) <= 90
            && abs($longitudeAsal) <= 180
            && abs($longitudeTujuan) <= 180;
    }

    /**
     * @param  array{latitude: float, longitude: float}  $asal
     * @param  array{latitude: float, longitude: float}  $tujuan
     * @return array{jarak_km: float, durasi_menit: int, polyline: list<array{latitude: float, longitude: float}>}|null
     */
    private function ambilRute(array $asal, array $tujuan): ?array
    {
        $dasar = rtrim((string) config('rute.base_url'), '/');
        $profil = trim((string) config('rute.profil', 'driving')) ?: 'driving';
        $waktu = max(1, (int) config('rute.timeout', 3));
        $koordinat = sprintf(
            '%F,%F;%F,%F',
            $asal['longitude'],
            $asal['latitude'],
            $tujuan['longitude'],
            $tujuan['latitude'],
        );

        try {
            $respons = Http::withHeaders([
                'User-Agent' => (string) config('rute.user_agent', 'MakanYuk/1.0 (com.kelompok1.makanyuk)'),
            ])
                ->acceptJson()
                ->connectTimeout(min(2, $waktu))
                ->timeout($waktu)
                ->get($dasar.'/route/v1/'.$profil.'/'.$koordinat, [
                    'overview' => 'full',
                    'geometries' => 'geojson',
                    'steps' => 'false',
                    'alternatives' => 'false',
                ]);

            if (! $respons->successful()) {
                Log::warning('Layanan rute menolak permintaan.', [
                    'status' => $respons->status(),
                ]);

                return null;
            }

            if ($respons->json('code') !== 'Ok') {
                return null;
            }

            $rute = $respons->json('routes.0');
            if (! is_array($rute)) {
                return null;
            }

            $jarak = $rute['distance'] ?? null;
            $durasi = $rute['duration'] ?? null;
            if (! is_numeric($jarak) || ! is_numeric($durasi)) {
                return null;
            }

            $mentah = $rute['geometry']['coordinates'] ?? null;
            if (! is_array($mentah) || count($mentah) < 2) {
                return null;
            }

            $polyline = [];
            foreach ($mentah as $titik) {
                if (! is_array($titik) || ! isset($titik[0], $titik[1]) || ! is_numeric($titik[0]) || ! is_numeric($titik[1])) {
                    continue;
                }

                $bujur = (float) $titik[0];
                $lintang = (float) $titik[1];
                if (! is_finite($lintang) || ! is_finite($bujur)) {
                    continue;
                }

                $polyline[] = [
                    'latitude' => $lintang,
                    'longitude' => $bujur,
                ];
            }

            if (count($polyline) < 2) {
                return null;
            }

            return [
                'jarak_km' => round(((float) $jarak) / 1000, 1),
                'durasi_menit' => max(1, (int) ceil(((float) $durasi) / 60)),
                'polyline' => $polyline,
            ];
        } catch (Throwable $exception) {
            Log::warning('Layanan rute tidak dapat dihubungi.', [
                'pesan' => $exception->getMessage(),
            ]);

            return null;
        }
    }
}
