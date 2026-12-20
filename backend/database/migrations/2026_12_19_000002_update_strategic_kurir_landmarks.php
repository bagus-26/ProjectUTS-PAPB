<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        $rows = DB::table('kurir')->select('id', 'nama', 'wilayah')->get();

        foreach ($rows as $row) {
            $teks = strtolower($row->nama.' '.$row->wilayah);

            if (str_contains($teks, 'kampus') || str_contains($teks, 'soepraoen')) {
                DB::table('kurir')->where('id', $row->id)->update([
                    'patokan_nama' => 'Kampus ITSK RS dr. Soepraoen, Sukun',
                    'patokan_latitude' => -7.9912,
                    'patokan_longitude' => 112.6208,
                    'jarak_min_km' => 0,
                    'jarak_maks_km' => 5.0,
                ]);
            } elseif (str_contains($teks, 'dalam kota') || (str_contains($teks, 'kota malang') && ! str_contains($teks, 'kabupaten'))) {
                DB::table('kurir')->where('id', $row->id)->update([
                    'patokan_nama' => 'Hub Pusat Kota — Alun-Alun Tugu, Klojen',
                    'patokan_latitude' => -7.9778,
                    'patokan_longitude' => 112.6339,
                    'jarak_min_km' => 0,
                    'jarak_maks_km' => 15.0,
                ]);
            } else {
                DB::table('kurir')->where('id', $row->id)->update([
                    'patokan_nama' => 'Hub Malang Raya — Terminal Gadang / Hamid Rusdi',
                    'patokan_latitude' => -8.0185,
                    'patokan_longitude' => 112.6330,
                    'jarak_min_km' => 0,
                    'jarak_maks_km' => null,
                ]);
            }
        }
    }

    public function down(): void
    {
        DB::table('kurir')->update([
            'patokan_latitude' => -7.9912,
            'patokan_longitude' => 112.6208,
        ]);
    }
};
