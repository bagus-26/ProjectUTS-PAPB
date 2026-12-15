<?php

return [
    'nama' => env('TOKO_NAMA', 'MakanYuk!'),
    'latitude' => (float) env('TOKO_LATITUDE', -7.9666),
    'longitude' => (float) env('TOKO_LONGITUDE', 112.6326),
    'faktor_jalan' => (float) env('TOKO_FAKTOR_JALAN', 1.25),
    'jarak_dasar_km' => (float) env('TOKO_JARAK_DASAR_KM', 2.0),
    'tarif_minimum' => (int) env('TOKO_ONGKIR_MINIMUM', 5000),
    'tarif_per_km' => (int) env('TOKO_ONGKIR_PER_KM', 2500),
];
