<?php

namespace Tests\Feature;

use App\Models\Keranjang;
use App\Models\Kurir;
use App\Models\MetodePembayaran;
use App\Models\Pelanggan;
use App\Models\Pesanan;
use App\Models\Produk;
use App\Models\Toko;
use App\Models\User;
use App\Models\WebhookLog;
use App\Support\JwtToken;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Tests\TestCase;

class UasComplianceTest extends TestCase
{
    use RefreshDatabase;

    private function siapkanPesananXendit(): array
    {
        config()->set('xendit.secret_key', 'xnd_development_uji_rahasia');
        config()->set('xendit.callback_token', 'cb-token-uas-2026');
        config()->set('jwt.secret', 'shared-jwt-secret-server2-server3');

        Http::fake([
            '*' => Http::response([
                'id' => 'inv_uas_001',
                'invoice_url' => 'https://checkout.xendit.co/web/inv_uas_001',
                'status' => 'PENDING',
            ], 200),
        ]);

        $reg = $this->postJson('/api/auth/register', [
            'nama' => 'Sari Pembeli',
            'email' => 'sari@makanyuk.test',
            'phone' => '081234567801',
            'password' => 'rahasia123',
        ])->assertCreated();

        $token = (string) $reg->json('data.token');
        $headers = ['Authorization' => 'Bearer '.$token];

        Toko::query()->create([
            'nama' => 'MakanYuk! Sukun',
            'jam_buka' => '00:00',
            'jam_tutup' => '23:59',
            'tutup_manual' => false,
        ]);

        $kurir = Kurir::query()->create([
            'nama' => 'Kurir Toko — Area Kampus',
            'wilayah' => 'Sekitar ITSK RS dr. Soepraoen',
            'tarif' => 5000,
            'aktif' => true,
        ]);

        MetodePembayaran::query()->create([
            'kode' => 'xendit_qris',
            'nama' => 'QRIS',
            'aktif' => true,
        ]);

        $produk = Produk::query()->create([
            'nama' => 'Ayam Bakar Madu',
            'harga' => 25000,
            'kategori' => 'Makanan',
            'stok' => 10,
            'tersedia' => true,
        ]);

        $pelanggan = Pelanggan::query()->where('email', 'sari@makanyuk.test')->firstOrFail();

        Keranjang::query()->create([
            'pelanggan_id' => $pelanggan->id,
            'produk_id' => $produk->id,
            'jumlah' => 2,
        ]);

        $checkout = $this->postJson('/api/checkout', [
            'nama_penerima' => 'Sari Pembeli',
            'alamat_penerima' => 'Jl. S. Supriadi No. 22, Sukun',
            'latitude' => -7.9912,
            'longitude' => 112.6208,
            'kurir_id' => $kurir->id,
            'metode_pembayaran' => 'xendit_qris',
        ], [...$headers, 'X-Kunci-Idempoten' => (string) Str::uuid()])->assertCreated();

        $pesanan = Pesanan::query()->findOrFail((int) $checkout->json('data.id'));

        return compact('token', 'headers', 'pelanggan', 'produk', 'pesanan');
    }

    public function test_jwt_stateless_lintas_server_dan_pencabutan(): void
    {
        config()->set('jwt.secret', 'shared-jwt-secret-server2-server3');

        $reg = $this->postJson('/api/auth/register', [
            'nama' => 'Rafi Lintas Server',
            'email' => 'rafi@makanyuk.test',
            'phone' => '081333444555',
            'password' => 'rahasia123',
        ])->assertCreated();

        $token = (string) $reg->json('data.token');
        $this->assertSame(2, substr_count($token, '.'));

        $payload = JwtToken::verifikasi($token);
        $this->assertIsArray($payload);
        $this->assertSame('rafi@makanyuk.test', $payload['email']);

        // Token tetap sah saat diverifikasi dengan konfigurasi bersih (simulasi Server 3)
        $headers = ['Authorization' => 'Bearer '.$token];
        $this->getJson('/api/auth/me', $headers)->assertOk();

        // Token yang dimanipulasi ditolak 401
        $this->getJson('/api/auth/me', ['Authorization' => 'Bearer '.$token.'tampered'])
            ->assertStatus(401);

        // Logout mencabut token
        $this->postJson('/api/auth/logout', [], $headers)->assertOk();
        $this->getJson('/api/auth/me', $headers)->assertStatus(401);
    }

    public function test_webhook_signature_palsu_ditolak_401_dan_tercatat_di_log(): void
    {
        $siap = $this->siapkanPesananXendit();

        $this->postJson('/api/xendit/callback', [
            'id' => 'inv_uas_001',
            'external_id' => $siap['pesanan']->nomor_pesanan,
            'status' => 'PAID',
        ], ['x-callback-token' => 'token-palsu-salah'])
            ->assertStatus(401);

        $siap['pesanan']->refresh();
        $this->assertSame('menunggu_pembayaran', $siap['pesanan']->status);

        $log = WebhookLog::query()->latest('id')->firstOrFail();
        $this->assertFalse($log->signature_valid);
        $this->assertSame(401, $log->http_status);
        $this->assertSame($siap['pesanan']->nomor_pesanan, $log->external_id);
    }

    public function test_webhook_paid_valid_langsung_dibayar_idempoten_dan_riwayat_status_tercatat(): void
    {
        $siap = $this->siapkanPesananXendit();

        // Klien mobile dilarang memalsukan status dibayar
        $this->patchJson('/api/pesanan/'.$siap['pesanan']->id.'/status', [
            'status' => 'dibayar',
        ], $siap['headers'])->assertStatus(403);

        // Webhook PAID pertama memindahkan status langsung menjadi 'dibayar'
        $this->postJson('/api/webhooks/payment', [
            'id' => 'inv_uas_001',
            'external_id' => $siap['pesanan']->nomor_pesanan,
            'status' => 'PAID',
            'paid_amount' => 55000,
        ], ['x-callback-token' => 'cb-token-uas-2026'])
            ->assertOk()
            ->assertJsonPath('duplikat', false);

        $siap['pesanan']->refresh()->load('riwayatStatus');
        $this->assertSame('dibayar', $siap['pesanan']->status);
        $this->assertNotNull($siap['pesanan']->dibayar_pada);
        $this->assertCount(2, $siap['pesanan']->riwayatStatus);
        $this->assertSame('menunggu_pembayaran', $siap['pesanan']->riwayatStatus[0]->status_baru);
        $this->assertSame('dibayar', $siap['pesanan']->riwayatStatus[1]->status_baru);
        $this->assertSame('webhook_xendit', $siap['pesanan']->riwayatStatus[1]->aktor);

        // Webhook PAID kedua (duplikat) tetap 200 OK tetapi idempoten
        $this->postJson('/api/xendit/callback', [
            'id' => 'inv_uas_001',
            'external_id' => $siap['pesanan']->nomor_pesanan,
            'status' => 'PAID',
        ], ['x-callback-token' => 'cb-token-uas-2026'])
            ->assertOk()
            ->assertJsonPath('duplikat', true);

        $siap['pesanan']->refresh()->load('riwayatStatus');
        $siap['produk']->refresh();
        $this->assertSame('dibayar', $siap['pesanan']->status);
        $this->assertCount(2, $siap['pesanan']->riwayatStatus);
        $this->assertSame(8, $siap['produk']->stok);

        $logTerbaru = WebhookLog::query()->latest('id')->firstOrFail();
        $this->assertTrue($logTerbaru->signature_valid);
        $this->assertTrue($logTerbaru->duplikat);
        $this->assertFalse($logTerbaru->diproses);
    }

    public function test_admin_webhook_logs_detail_pesanan_riwayat_dan_swagger_docs(): void
    {
        $siap = $this->siapkanPesananXendit();

        $this->postJson('/api/webhooks/payment', [
            'id' => 'inv_uas_001',
            'external_id' => $siap['pesanan']->nomor_pesanan,
            'status' => 'PAID',
        ], ['x-callback-token' => 'cb-token-uas-2026'])->assertOk();

        $admin = User::query()->create([
            'name' => 'Admin Audit',
            'email' => 'admin-audit@makanyuk.test',
            'password' => 'admin12345',
            'is_admin' => true,
            'email_verified_at' => now(),
        ]);

        $this->actingAs($admin)
            ->get('/admin/webhook-logs')
            ->assertOk()
            ->assertSee($siap['pesanan']->nomor_pesanan)
            ->assertSee('VALID');

        $this->actingAs($admin)
            ->get('/admin/pesanan/'.$siap['pesanan']->id)
            ->assertOk()
            ->assertSee('Riwayat Perubahan Status (Audit Trail)')
            ->assertSee('webhook_xendit');

        $this->get('/api-docs')->assertOk();
        $this->get('/api')->assertOk();
    }
}
