<?php

namespace Tests\Feature;

use App\Services\RajaOngkirService;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class RajaOngkirTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        Cache::flush();
        config()->set('rajaongkir.api_key', 'kunci-uji');
        config()->set('rajaongkir.base_url', 'https://rajaongkir.test/api/v1');
        config()->set('rajaongkir.origin_id', '46775');
        config()->set('rajaongkir.courier', 'jne');
        config()->set('rajaongkir.berat_gram', 1000);
        config()->set('rajaongkir.timeout', 4);
    }

    public function test_ongkos_kirim_memakai_layanan_termurah(): void
    {
        Http::fake([
            'https://rajaongkir.test/api/v1/destination/*' => Http::response([
                'data' => [['id' => 46757, 'label' => 'LOWOKWARU, MALANG']],
            ]),
            'https://rajaongkir.test/api/v1/calculate/*' => Http::response([
                'data' => [
                    ['code' => 'jne', 'service' => 'CTC', 'cost' => 12000],
                    ['code' => 'jne', 'service' => 'JTR', 'cost' => 40000],
                    ['code' => 'jne', 'service' => 'REG', 'cost' => 9000],
                ],
            ]),
        ]);

        $ongkir = app(RajaOngkirService::class)->ongkosKirim('Lowokwaru, Kota Malang');

        $this->assertSame(9000, $ongkir);
        Http::assertSent(fn (Request $request): bool => str_contains($request->url(), '/calculate/domestic-cost')
            && $request['origin'] === '46775'
            && $request['destination'] === '46757'
            && $request['weight'] === 1000
            && $request['courier'] === 'jne');
    }

    public function test_ongkos_kirim_null_saat_api_gagal(): void
    {
        Http::fake(['*' => Http::response([], 500)]);
        Cache::flush();

        $this->assertNull(app(RajaOngkirService::class)->ongkosKirim('Lowokwaru'));
    }

    public function test_tujuan_kosong_tidak_memanggil_api(): void
    {
        Http::fake();

        $this->assertNull(app(RajaOngkirService::class)->ongkosKirim('   '));
        Http::assertNothingSent();
    }
}
