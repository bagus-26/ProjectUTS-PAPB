<?php

namespace Tests\Feature;

use App\Models\Pelanggan;
use App\Models\Promo;
use App\Models\UserVoucher;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PromoRedeemCodeTest extends TestCase
{
    use RefreshDatabase;

    public function test_kode_promo_hanya_dapat_diklaim_satu_kali_oleh_pelanggan(): void
    {
        $token = 'token-redeem-code-test';
        $pelanggan = Pelanggan::query()->create([
            'nama' => 'Pelanggan Uji',
            'email' => 'redeem-code@makanyuk.test',
            'phone' => '081234567890',
            'password' => 'rahasia123',
            'token' => hash('sha256', $token),
            'token_expires_at' => now()->addDays(30),
        ]);
        $promo = Promo::query()->create([
            'code' => 'KODEUJI',
            'title' => 'Promo uji',
            'description' => 'Promo untuk pengujian klaim kode.',
            'discount_type' => 'fixed',
            'discount_value' => 5000,
            'min_order' => 0,
            'point_cost' => 0,
            'is_active' => true,
        ]);
        $headers = ['Authorization' => 'Bearer '.$token];

        $this->postJson('/api/promos/redeem-code', ['code' => 'kodeuji'], $headers)
            ->assertCreated()
            ->assertJsonPath('data.voucher.promo_id', $promo->id);

        $this->postJson('/api/promos/redeem-code', ['code' => 'KODEUJI'], $headers)
            ->assertStatus(409)
            ->assertJsonPath('data.alasan', 'sudah_diklaim');

        $this->assertSame(1, UserVoucher::query()
            ->where('user_id', $pelanggan->id)
            ->where('promo_id', $promo->id)
            ->count());
    }
}
