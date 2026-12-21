<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Rute Jalan (OSRM)
    |--------------------------------------------------------------------------
    |
    | Polyline rute yang mengikuti jalan dihitung memakai layanan OSRM. Bila
    | layanan tidak dapat dihubungi, pemanggil memakai jarak garis lurus dan
    | polyline dua titik sebagai cadangan sehingga peta tetap berfungsi.
    |
    */

    'aktif' => (bool) env('RUTE_AKTIF', true),

    'base_url' => env('RUTE_BASE_URL', 'https://router.project-osrm.org'),

    'profil' => env('RUTE_PROFIL', 'driving'),

    'timeout' => (int) env('RUTE_TIMEOUT', 2),

    'cache_minutes' => (int) env('RUTE_CACHE_MINUTES', 1440),

    'user_agent' => env('RUTE_USER_AGENT', 'MakanYuk/1.0 (com.kelompok1.makanyuk)'),

];
