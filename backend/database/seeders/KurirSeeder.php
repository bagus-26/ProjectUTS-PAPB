<?php

namespace Database\Seeders;

use App\Models\Kurir;
use Illuminate\Database\Seeder;

class KurirSeeder extends Seeder
{
    /**
     * Run the database seeds.
     */
    public function run(): void
    {
        $kurir = [
            [
                'nama' => 'Kurir Toko — Area Kampus',
                'wilayah' => 'Sekitar ITSK RS dr. Soepraoen',
                'patokan_nama' => 'Kampus ITSK RS dr. Soepraoen, Sukun',
                'patokan_latitude' => -7.9912,
                'patokan_longitude' => 112.6208,
                'jarak_min_km' => 0,
                'jarak_maks_km' => 5.0,
                'tarif' => 5000,
            ],
            [
                'nama' => 'Kurir Toko — Dalam Kota',
                'wilayah' => 'Kota Malang',
                'patokan_nama' => 'Hub Pusat Kota — Alun-Alun Tugu, Klojen',
                'patokan_latitude' => -7.9778,
                'patokan_longitude' => 112.6339,
                'jarak_min_km' => 0,
                'jarak_maks_km' => 15.0,
                'tarif' => 10000,
            ],
            [
                'nama' => 'Kurir Toko — Kabupaten',
                'wilayah' => 'Kabupaten Malang',
                'patokan_nama' => 'Hub Malang Raya — Terminal Gadang / Hamid Rusdi',
                'patokan_latitude' => -8.0185,
                'patokan_longitude' => 112.6330,
                'jarak_min_km' => 0,
                'jarak_maks_km' => null,
                'tarif' => 18000,
            ],
        ];

        foreach ($kurir as $data) {
            Kurir::query()->updateOrCreate(
                ['nama' => $data['nama']],
                [
                    'wilayah' => $data['wilayah'],
                    'patokan_nama' => $data['patokan_nama'],
                    'patokan_latitude' => $data['patokan_latitude'],
                    'patokan_longitude' => $data['patokan_longitude'],
                    'jarak_min_km' => $data['jarak_min_km'],
                    'jarak_maks_km' => $data['jarak_maks_km'],
                    'tarif' => $data['tarif'],
                    'aktif' => true,
                ],
            );
        }
    }
}
