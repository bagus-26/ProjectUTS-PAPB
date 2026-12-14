<?php

namespace Tests\Feature;

use App\Models\DeviceToken;
use App\Models\Pelanggan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class DeviceTokenTest extends TestCase
{
    use RefreshDatabase;

    public function test_pelanggan_dapat_menyimpan_dan_menghapus_token_perangkat(): void
    {
        $pelanggan = $this->pelanggan('token-uji');

        $this->postJson('/api/device-tokens', [
            'token' => 'fcm-token-123',
            'platform' => 'android',
        ], ['Authorization' => 'Bearer token-uji'])
            ->assertOk()
            ->assertJsonPath('status', 'sukses');

        $this->assertDatabaseHas('device_tokens', [
            'pelanggan_id' => $pelanggan->id,
            'token' => 'fcm-token-123',
            'platform' => 'android',
        ]);

        $this->deleteJson('/api/device-tokens', [
            'token' => 'fcm-token-123',
        ], ['Authorization' => 'Bearer token-uji'])
            ->assertOk();

        $this->assertDatabaseMissing('device_tokens', ['token' => 'fcm-token-123']);
    }

    public function test_token_perangkat_dipindahkan_bila_dipakai_akun_lain(): void
    {
        $pertama = $this->pelanggan('token-satu');
        $kedua = $this->pelanggan('token-dua');

        DeviceToken::query()->create([
            'pelanggan_id' => $pertama->id,
            'token' => 'fcm-token-bersama',
            'platform' => 'android',
        ]);

        $this->postJson('/api/device-tokens', [
            'token' => 'fcm-token-bersama',
        ], ['Authorization' => 'Bearer token-dua'])->assertOk();

        $this->assertDatabaseHas('device_tokens', [
            'pelanggan_id' => $kedua->id,
            'token' => 'fcm-token-bersama',
        ]);
        $this->assertSame(1, DeviceToken::query()->count());
    }

    public function test_endpoint_token_perangkat_menolak_tanpa_sesi(): void
    {
        $this->postJson('/api/device-tokens', ['token' => 'fcm-token-123'])
            ->assertStatus(401);
    }

    private function pelanggan(string $token): Pelanggan
    {
        return Pelanggan::query()->create([
            'nama' => 'Pelanggan '.$token,
            'email' => $token.'@example.com',
            'token' => hash('sha256', $token),
        ]);
    }
}
