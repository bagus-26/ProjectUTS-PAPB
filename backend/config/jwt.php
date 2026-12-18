<?php

return [
    'secret' => (string) env('JWT_SECRET', env('APP_KEY', 'makanyuk-jwt-secret')),
    'issuer' => (string) env('APP_URL', 'https://artandyo.cloud'),
    'ttl_days' => (int) env('JWT_TTL_DAYS', 30),
];
