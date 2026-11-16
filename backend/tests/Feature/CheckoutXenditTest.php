<?php

namespace Tests\Feature;

use App\Exceptions\ApiException;
use App\Services\PembayaranService;
use Tests\TestCase;

class CheckoutXenditTest extends TestCase
{
    public function test_checkout_metode_xendit_memerlukan_secret_key(): void
    {
        config()->set('xendit.secret_key', '');

        $this->expectException(ApiException::class);
        $this->expectExceptionCode(503);

        app(PembayaranService::class)->pastikanTerkonfigurasi('xendit_qris');
    }

}
