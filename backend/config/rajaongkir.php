<?php

return [

    /*
    |--------------------------------------------------------------------------
    | RajaOngkir (Komerce)
    |--------------------------------------------------------------------------
    |
    | Ongkos kirim dihitung di server memakai API RajaOngkir Komerce. Bila
    | kunci kosong atau API tidak dapat dihubungi, tarif kurir internal dipakai
    | sebagai cadangan sehingga checkout tetap berjalan.
    |
    */

    'api_key' => env('RAJAONGKIR_API_KEY'),

    'base_url' => env('RAJAONGKIR_BASE_URL', 'https://rajaongkir.komerce.id/api/v1'),

    // ID tujuan asal pengiriman: SUKUN, SUKUN, MALANG, JAWA TIMUR, 65147.
    'origin_id' => env('RAJAONGKIR_ORIGIN_ID', '46775'),

    'courier' => env('RAJAONGKIR_COURIER', 'jne'),

    // Berat default setiap pesanan (gram) karena produk belum punya berat.
    'berat_gram' => (int) env('RAJAONGKIR_BERAT_GRAM', 1000),

    'timeout' => (int) env('RAJAONGKIR_TIMEOUT', 4),

    'cache_minutes' => (int) env('RAJAONGKIR_CACHE_MINUTES', 10),

];
