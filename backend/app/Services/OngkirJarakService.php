<?php

namespace App\Services;

use App\Models\Kurir;
use Illuminate\Support\Collection;

/**
 * Menghitung jarak dan ongkos kirim berdasarkan koordinat toko vs tujuan pelanggan.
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

        $tokoLat = (float) config('toko.latitude', -7.9666);
        $tokoLng = (float) config('toko.longitude', 112.6326);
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
     * @param  Collection<int, Kurir>  $kurirAktif
     */
    public function kurirDisarankanId(Collection $kurirAktif, float $jarakKm): ?int
    {
        if ($kurirAktif->isEmpty()) {
            return null;
        }

        $terurut = $kurirAktif->sortBy('tarif')->values();
        $jumlah = $terurut->count();

        if ($jarakKm <= 3.0 || $jumlah === 1) {
            return (int) $terurut->first()->id;
        }

        if ($jarakKm <= 12.0) {
            $indeksTengah = (int) floor(($jumlah - 1) / 2);

            return (int) $terurut->get($indeksTengah)->id;
        }

        return (int) $terurut->last()->id;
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
