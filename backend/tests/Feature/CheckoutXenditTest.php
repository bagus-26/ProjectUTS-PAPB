<?php

namespace Tests\Feature;

use App\Exceptions\ApiException;
use App\Exceptions\XenditException;
use App\Models\Pesanan;
use App\Services\PembayaranService;
use App\Services\XenditService;
use Illuminate\Support\Facades\Http;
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

    public function test_kunci_live_ditolak_dan_tidak_dikirim_ke_xendit(): void
    {
        config()->set('xendit.secret_key', 'xnd_production_uji_rahasia');
        Http::fake();

        $xendit = app(XenditService::class);

        $this->assertFalse($xendit->siap());

        try {
            $xendit->buatInvoice(new Pesanan, 'xendit_qris');
            $this->fail('Kunci Live seharusnya ditolak.');
        } catch (XenditException $exception) {
            $this->assertStringContainsString('dikunci ke mode Test', $exception->getMessage());
        }

        Http::assertNothingSent();
    }
}
