<?php

return [
    'nama' => env('TOKO_NAMA', 'MakanYuk!'),
    // Titik toko di Sukun, Kota Malang (area ITSK RS dr. Soepraoen)
    'latitude' => (float) env('TOKO_LATITUDE', -7.9912),
    'longitude' => (float) env('TOKO_LONGITUDE', 112.6208),
    'faktor_jalan' => (float) env('TOKO_FAKTOR_JALAN', 1.25),
    'jarak_dasar_km' => (float) env('TOKO_JARAK_DASAR_KM', 2.0),
    'tarif_minimum' => (int) env('TOKO_ONGKIR_MINIMUM', 5000),
    'tarif_per_km' => (int) env('TOKO_ONGKIR_PER_KM', 2500),
    'batas_kurir_kampus_km' => (float) env('TOKO_BATAS_KURIR_KAMPUS_KM', 5.0),
    'batas_kota' => [
        'lat_min' => -8.055,
        'lat_max' => -7.910,
        'lng_min' => 112.565,
        'lng_max' => 112.695,
    ],
];
