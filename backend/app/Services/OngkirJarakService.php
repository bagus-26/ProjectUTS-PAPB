<?php

namespace App\Services;

use App\Models\Kurir;
use Illuminate\Support\Collection;

/**
 * Menghitung jarak, ongkos kirim, deteksi luar kota, dan kelayakan kurir
 * berdasarkan titik asal Sukun (Kota Malang) vs tujuan pelanggan.
 */
class OngkirJarakService
{
    public function jarakKm(?float $latitude, ?float $longitude): ?float
    {
        if ($latitude === null || $longitude === null) {
            return null;
        }

        if (! is_finite($latitude) || ! is_finite($longitude)) {
            return null;
        }

        $tokoLat = (float) config('toko.latitude', -7.9912);
        $tokoLng = (float) config('toko.longitude', 112.6208);
        $faktorJalan = max(1.0, (float) config('toko.faktor_jalan', 1.25));

        $lat1 = deg2rad($tokoLat);
        $lng1 = deg2rad($tokoLng);
        $lat2 = deg2rad($latitude);
        $lng2 = deg2rad($longitude);

        $deltaLat = $lat2 - $lat1;
        $deltaLng = $lng2 - $lng1;

        $a = sin($deltaLat / 2) ** 2
            + cos($lat1) * cos($lat2) * (sin($deltaLng / 2) ** 2);
        $c = 2 * atan2(sqrt($a), sqrt(max(0.0, 1.0 - $a)));

        $jarakLurus = 6371.0 * $c;

        return round($jarakLurus * $faktorJalan, 1);
    }

    public function ongkosKirim(?float $latitude, ?float $longitude): ?int
    {
        $jarakKm = $this->jarakKm($latitude, $longitude);

        if ($jarakKm === null) {
            return null;
        }

        return $this->hitungTarifDariJarak($jarakKm);
    }

    /**
     * @return array{jarak_km: float, ongkos_kirim: int}|null
     */
    public function hitung(?float $latitude, ?float $longitude): ?array
    {
        $jarakKm = $this->jarakKm($latitude, $longitude);

        if ($jarakKm === null) {
            return null;
        }

        return [
            'jarak_km' => $jarakKm,
            'ongkos_kirim' => $this->hitungTarifDariJarak($jarakKm),
        ];
    }

    /**
     * Menentukan apakah tujuan berada di luar wilayah Kota Malang.
     */
    public function apakahLuarKota(?float $latitude, ?float $longitude, ?string $tujuan = null): bool
    {
        if ($latitude !== null && $longitude !== null && is_finite($latitude) && is_finite($longitude)) {
            $batas = config('toko.batas_kota', []);
            $latMin = (float) ($batas['lat_min'] ?? -8.055);
            $latMax = (float) ($batas['lat_max'] ?? -7.910);
            $lngMin = (float) ($batas['lng_min'] ?? 112.565);
            $lngMax = (float) ($batas['lng_max'] ?? 112.695);

            if ($latitude < $latMin || $latitude > $latMax || $longitude < $lngMin || $longitude > $lngMax) {
                return true;
            }
        }

        $teks = strtolower(trim((string) $tujuan));
        if ($teks === '') {
            return false;
        }

        if (
            str_contains($teks, 'kabupaten malang')
            || str_contains($teks, 'kab. malang')
            || str_contains($teks, 'kab malang')
            || str_contains($teks, 'malang regency')
        ) {
            return true;
        }

        if (! str_contains($teks, 'kota malang')) {
            $polaLuarKota = '/\b(kota batu|batu|kepanjen|singosari|lawang|pakisaji|pakis|dau|karangploso|wagir|bululawang|turen|gondanglegi|dampit|tumpang|poncokusumo|tajinan|sumberpucung|surabaya|sidoarjo|pasuruan|probolinggo|blitar|kediri|mojokerto|jombang|jember|jakarta|bandung|semarang|yogyakarta|jogja|denpasar|bali)\b/i';
            if (preg_match($polaLuarKota, $teks) === 1) {
                return true;
            }
        }

        return false;
    }

    public function apakahKurirKampus(Kurir $kurir): bool
    {
        $teks = strtolower($kurir->nama.' '.$kurir->wilayah);

        return str_contains($teks, 'kampus') || str_contains($teks, 'soepraoen');
    }

    public function apakahKurirDalamKota(Kurir $kurir): bool
    {
        if ($this->apakahKurirKampus($kurir)) {
            return false;
        }

        $teks = strtolower($kurir->nama.' '.$kurir->wilayah);

        if (str_contains($teks, 'kabupaten')) {
            return false;
        }

        return str_contains($teks, 'dalam kota') || str_contains($teks, 'kota malang');
    }

    /**
     * Mengevaluasi kelayakan kurir berdasarkan radius 5 km dari Sukun dan batas Kota Malang.
     *
     * @return array{tersedia: bool, alasan_tidak_tersedia: string|null, jarak_km: float|null, luar_kota: bool}
     */
    public function evaluasiKurir(
        Kurir $kurir,
        ?float $latitude,
        ?float $longitude,
        ?string $tujuan = null,
    ): array {
        $jarakKm = $this->jarakKm($latitude, $longitude);
        $luarKota = $this->apakahLuarKota($latitude, $longitude, $tujuan);
        $batasKampus = max(0.5, (float) config('toko.batas_kurir_kampus_km', 5.0));

        if ($this->apakahKurirKampus($kurir)) {
            if ($luarKota) {
                return [
                    'tersedia' => false,
                    'alasan_tidak_tersedia' => 'Kurir kampus tidak tersedia untuk pengiriman ke luar Kota Malang.',
                    'jarak_km' => $jarakKm,
                    'luar_kota' => true,
                ];
            }

            if ($jarakKm !== null && $jarakKm > $batasKampus) {
                return [
                    'tersedia' => false,
                    'alasan_tidak_tersedia' => 'Kurir kampus hanya tersedia dalam radius 5 km dari Sukun.',
                    'jarak_km' => $jarakKm,
                    'luar_kota' => false,
                ];
            }
        } elseif ($this->apakahKurirDalamKota($kurir) && $luarKota) {
            return [
                'tersedia' => false,
                'alasan_tidak_tersedia' => 'Kurir dalam kota hanya tersedia untuk pengiriman di Kota Malang.',
                'jarak_km' => $jarakKm,
                'luar_kota' => true,
            ];
        }

        return [
            'tersedia' => true,
            'alasan_tidak_tersedia' => null,
            'jarak_km' => $jarakKm,
            'luar_kota' => $luarKota,
        ];
    }

    /**
     * Memilih kurir terbaik yang memenuhi syarat radius dan wilayah.
     *
     * @param  Collection<int, Kurir>  $kurirAktif
     */
    public function kurirDisarankanId(
        Collection $kurirAktif,
        ?float $jarakKm,
        bool $luarKota = false,
        ?string $tujuan = null,
        ?float $latitude = null,
        ?float $longitude = null,
    ): ?int {
        $tersedia = $kurirAktif
            ->filter(fn (Kurir $kurir): bool => $this->evaluasiKurir($kurir, $latitude, $longitude, $tujuan)['tersedia'])
            ->sortBy('tarif')
            ->values();

        if ($tersedia->isEmpty()) {
            return null;
        }

        $batasKampus = max(0.5, (float) config('toko.batas_kurir_kampus_km', 5.0));

        if (! $luarKota && $jarakKm !== null && $jarakKm <= $batasKampus) {
            $kampus = $tersedia->first(fn (Kurir $k): bool => $this->apakahKurirKampus($k));

            return (int) ($kampus?->id ?? $tersedia->first()->id);
        }

        if (! $luarKota) {
            $dalamKota = $tersedia->first(fn (Kurir $k): bool => $this->apakahKurirDalamKota($k));

            return (int) ($dalamKota?->id ?? $tersedia->first()->id);
        }

        $luar = $tersedia->first(
            fn (Kurir $k): bool => ! $this->apakahKurirKampus($k) && ! $this->apakahKurirDalamKota($k),
        );

        return (int) ($luar?->id ?? $tersedia->last()->id);
    }

    private function hitungTarifDariJarak(float $jarakKm): int
    {
        $jarakDasar = max(0.0, (float) config('toko.jarak_dasar_km', 2.0));
        $tarifMinimum = max(0, (int) config('toko.tarif_minimum', 5000));
        $tarifPerKm = max(0, (int) config('toko.tarif_per_km', 2500));

        if ($jarakKm <= $jarakDasar) {
            return $tarifMinimum;
        }

        $mentah = $tarifMinimum + (($jarakKm - $jarakDasar) * $tarifPerKm);

        return (int) (ceil($mentah / 500) * 500);
    }
}
