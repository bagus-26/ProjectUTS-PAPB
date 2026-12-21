<?php

namespace App\Services;

use App\Models\Kurir;
use Illuminate\Support\Collection;

/**
 * Menghitung jarak, ongkos kirim, deteksi luar kota, patokan koordinat,
 * dan kelayakan kurir berdasarkan titik patokan Sukun / kurir vs tujuan pelanggan.
 */
class OngkirJarakService
{
    public function __construct(
        private readonly RuteJalanService $ruteJalan,
    ) {}

    /**
     * @return array{nama: string, latitude: float, longitude: float}
     */
    public function koordinatPatokan(?Kurir $kurir = null): array
    {
        $defaultNama = (string) config('toko.nama', 'MakanYuk! Sukun');
        $defaultLat = (float) config('toko.latitude', -7.9912);
        $defaultLng = (float) config('toko.longitude', 112.6208);

        $nama = ($kurir?->patokan_nama !== null && trim($kurir->patokan_nama) !== '')
            ? trim($kurir->patokan_nama)
            : $defaultNama;
        $lat = ($kurir?->patokan_latitude !== null && is_finite((float) $kurir->patokan_latitude))
            ? (float) $kurir->patokan_latitude
            : $defaultLat;
        $lng = ($kurir?->patokan_longitude !== null && is_finite((float) $kurir->patokan_longitude))
            ? (float) $kurir->patokan_longitude
            : $defaultLng;

        return [
            'nama' => $nama,
            'latitude' => $lat,
            'longitude' => $lng,
        ];
    }

    public function jarakAntarTitikKm(
        ?float $latAsal,
        ?float $lngAsal,
        ?float $latTujuan,
        ?float $lngTujuan,
        bool $gunakanRuteJalan = true,
    ): ?float {
        if (! $gunakanRuteJalan) {
            return $this->jarakGarisLurusKm($latAsal, $lngAsal, $latTujuan, $lngTujuan);
        }

        return $this->ruteLengkap($latAsal, $lngAsal, $latTujuan, $lngTujuan)['jarak_km'];
    }

    /**
     * Rute perjalanan mengikuti jalan beserta jarak dan durasinya. Bila layanan
     * rute tidak tersedia, dipakai jarak garis lurus dan polyline dua titik.
     *
     * @return array{
     *     jarak_km: float|null,
     *     durasi_menit: int|null,
     *     polyline: list<array{latitude: float, longitude: float}>,
     *     mengikuti_jalan: bool
     * }
     */
    public function ruteLengkap(
        ?float $latAsal,
        ?float $lngAsal,
        ?float $latTujuan,
        ?float $lngTujuan,
    ): array {
        if ($this->koordinatValid($latAsal, $lngAsal, $latTujuan, $lngTujuan)) {
            $rute = $this->ruteJalan->rute($latAsal, $lngAsal, $latTujuan, $lngTujuan);

            if ($rute !== null) {
                return [
                    'jarak_km' => round($rute['jarak_km'], 1),
                    'durasi_menit' => $rute['durasi_menit'],
                    'polyline' => $rute['polyline'],
                    'mengikuti_jalan' => true,
                ];
            }

            return [
                'jarak_km' => $this->jarakGarisLurusKm($latAsal, $lngAsal, $latTujuan, $lngTujuan),
                'durasi_menit' => null,
                'polyline' => [
                    ['latitude' => $latAsal, 'longitude' => $lngAsal],
                    ['latitude' => $latTujuan, 'longitude' => $lngTujuan],
                ],
                'mengikuti_jalan' => false,
            ];
        }

        return [
            'jarak_km' => null,
            'durasi_menit' => null,
            'polyline' => [],
            'mengikuti_jalan' => false,
        ];
    }

    public function jarakGarisLurusKm(
        ?float $latAsal,
        ?float $lngAsal,
        ?float $latTujuan,
        ?float $lngTujuan,
    ): ?float {
        if (! $this->koordinatValid($latAsal, $lngAsal, $latTujuan, $lngTujuan)) {
            return null;
        }

        $faktorJalan = max(1.0, (float) config('toko.faktor_jalan', 1.25));

        $lat1 = deg2rad($latAsal);
        $lng1 = deg2rad($lngAsal);
        $lat2 = deg2rad($latTujuan);
        $lng2 = deg2rad($lngTujuan);

        $deltaLat = $lat2 - $lat1;
        $deltaLng = $lng2 - $lng1;

        $a = sin($deltaLat / 2) ** 2
            + cos($lat1) * cos($lat2) * (sin($deltaLng / 2) ** 2);
        $c = 2 * atan2(sqrt($a), sqrt(max(0.0, 1.0 - $a)));

        $jarakLurus = 6371.0 * $c;

        return round($jarakLurus * $faktorJalan, 1);
    }

    private function koordinatValid(
        ?float $latAsal,
        ?float $lngAsal,
        ?float $latTujuan,
        ?float $lngTujuan,
    ): bool {
        if ($latAsal === null || $lngAsal === null || $latTujuan === null || $lngTujuan === null) {
            return false;
        }

        return is_finite($latAsal)
            && is_finite($lngAsal)
            && is_finite($latTujuan)
            && is_finite($lngTujuan);
    }

    public function jarakKm(?float $latitude, ?float $longitude, bool $gunakanRuteJalan = false): ?float
    {
        $tokoLat = (float) config('toko.latitude', -7.9912);
        $tokoLng = (float) config('toko.longitude', 112.6208);

        return $this->jarakAntarTitikKm($tokoLat, $tokoLng, $latitude, $longitude, $gunakanRuteJalan);
    }

    public function jarakKurirKm(Kurir $kurir, ?float $latitude, ?float $longitude, bool $gunakanRuteJalan = false): ?float
    {
        $patokan = $this->koordinatPatokan($kurir);

        return $this->jarakAntarTitikKm($patokan['latitude'], $patokan['longitude'], $latitude, $longitude, $gunakanRuteJalan);
    }

    public function ongkosKirim(?float $latitude, ?float $longitude): ?int
    {
        $jarakKm = $this->jarakKm($latitude, $longitude);

        if ($jarakKm === null) {
            return null;
        }

        return $this->hitungTarifDariJarak($jarakKm);
    }

    public function ongkosKirimUntukKurir(Kurir $kurir, ?float $latitude, ?float $longitude): ?int
    {
        $jarakKm = $this->jarakKurirKm($kurir, $latitude, $longitude);

        if ($jarakKm === null) {
            return null;
        }

        $tarifJarak = $this->hitungTarifDariJarak($jarakKm);

        if ($this->apakahKurirKampus($kurir)) {
            return $tarifJarak;
        }

        return max((int) $kurir->tarif, $tarifJarak);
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

    public function labelPatokanJarak(Kurir $kurir): string
    {
        $patokan = $this->koordinatPatokan($kurir);
        $min = $kurir->jarak_min_km !== null ? (float) $kurir->jarak_min_km : 0.0;
        $maks = $kurir->jarak_maks_km !== null ? (float) $kurir->jarak_maks_km : null;

        if ($this->apakahKurirKampus($kurir)) {
            $batas = $maks ?? max(0.5, (float) config('toko.batas_kurir_kampus_km', 5.0));

            return sprintf('Radius %.0f – %.0f km dari %s', $min, $batas, $patokan['nama']);
        }

        if ($maks !== null) {
            return sprintf('Jarak %.0f – %.0f km • Patokan %s', $min, $maks, $patokan['nama']);
        }

        return sprintf('Malang Raya & Luar Kota • Patokan %s', $patokan['nama']);
    }

    /**
     * Mengevaluasi kelayakan kurir berdasarkan radius patokan dan batas Kota Malang.
     *
     * @return array{tersedia: bool, alasan_tidak_tersedia: string|null, jarak_km: float|null, luar_kota: bool}
     */
    public function evaluasiKurir(
        Kurir $kurir,
        ?float $latitude,
        ?float $longitude,
        ?string $tujuan = null,
    ): array {
        $jarakKm = $this->jarakKurirKm($kurir, $latitude, $longitude);
        $luarKota = $this->apakahLuarKota($latitude, $longitude, $tujuan);
        $patokan = $this->koordinatPatokan($kurir);
        $batasKampus = max(0.5, (float) ($kurir->jarak_maks_km ?? config('toko.batas_kurir_kampus_km', 5.0)));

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
                    'alasan_tidak_tersedia' => sprintf('Kurir kampus hanya tersedia dalam radius %.0f km dari %s.', $batasKampus, $patokan['nama']),
                    'jarak_km' => $jarakKm,
                    'luar_kota' => false,
                ];
            }
        } elseif ($this->apakahKurirDalamKota($kurir)) {
            if ($luarKota) {
                return [
                    'tersedia' => false,
                    'alasan_tidak_tersedia' => 'Kurir dalam kota hanya tersedia untuk pengiriman di Kota Malang.',
                    'jarak_km' => $jarakKm,
                    'luar_kota' => true,
                ];
            }

            if ($kurir->jarak_maks_km !== null && $jarakKm !== null && $jarakKm > (float) $kurir->jarak_maks_km) {
                return [
                    'tersedia' => false,
                    'alasan_tidak_tersedia' => sprintf('Jarak melebihi batas maksimal %.0f km untuk kurir dalam kota.', (float) $kurir->jarak_maks_km),
                    'jarak_km' => $jarakKm,
                    'luar_kota' => false,
                ];
            }
        } elseif ($kurir->jarak_maks_km !== null && $jarakKm !== null && $jarakKm > (float) $kurir->jarak_maks_km) {
            return [
                'tersedia' => false,
                'alasan_tidak_tersedia' => sprintf('Jarak melebihi batas maksimal %.0f km dari %s.', (float) $kurir->jarak_maks_km, $patokan['nama']),
                'jarak_km' => $jarakKm,
                'luar_kota' => $luarKota,
            ];
        }

        if ($kurir->jarak_min_km !== null && $jarakKm !== null && $jarakKm < (float) $kurir->jarak_min_km) {
            return [
                'tersedia' => false,
                'alasan_tidak_tersedia' => sprintf('Kurir ini melayani jarak minimal %.0f km dari %s.', (float) $kurir->jarak_min_km, $patokan['nama']),
                'jarak_km' => $jarakKm,
                'luar_kota' => $luarKota,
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

        if (! $luarKota) {
            $kampus = $tersedia->first(fn (Kurir $k): bool => $this->apakahKurirKampus($k));
            if ($kampus !== null) {
                $batasKampus = max(0.5, (float) ($kampus->jarak_maks_km ?? config('toko.batas_kurir_kampus_km', 5.0)));
                $jarakKampus = $this->jarakKurirKm($kampus, $latitude, $longitude) ?? $jarakKm;
                if ($jarakKampus !== null && $jarakKampus <= $batasKampus) {
                    return (int) $kampus->id;
                }
            }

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
