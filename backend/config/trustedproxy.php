<?php

return [
    // IP load balancer yang boleh mengirim X-Forwarded-*; dibaca Laravel
    // saat request sehingga tetap benar walau konfigurasi di-cache.
    'proxies' => env('TRUSTED_PROXIES'),
];
