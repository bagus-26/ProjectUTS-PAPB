<?php

namespace Tests\Feature;

use App\Models\Keranjang;
use App\Models\Kurir;
use App\Models\MetodePembayaran;
use App\Models\Pelanggan;
use App\Models\Produk;
use App\Models\Toko;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Tests\TestCase;

class CheckoutCoreTest extends TestCase
{
    use RefreshDatabase;

    private function siapkanDataDasar(bool $tutupManual = false): array
    {
        config()->set('xendit.secret_key', 'xnd_development_uji_rahasia');
        Http::fake([
            '*' => Http::response([
                'id' => 'inv_uji_123',
                'invoice_url' => 'https://checkout.xendit.co/web/inv_uji_123',
                'status' => 'PENDING',
            ], 200),
        ]);

        $token = 'token-checkout-1';
        $pelanggan = Pelanggan::query()->create([
            'nama' => 'Bagus',
            'email' => 'bagus@makanyuk.test',
            'phone' => '081234567890',
            'password' => 'rahasia123',
            'token' => hash('sha256', $token),
            'token_expires_at' => now()->addDays(30),
        ]);

        $toko = Toko::query()->create([
            'nama' => 'Warung MakanYuk!',
            'jam_buka' => '00:00',
            'jam_tutup' => '23:59',
            'tutup_manual' => $tutupManual,
        ]);

        $kurir = Kurir::query()->create([
            'nama' => 'Kurir Kampus',
            'wilayah' => 'Kota Malang',
            'tarif' => 6000,
            'aktif' => true,
        ]);

        MetodePembayaran::query()->create([
            'kode' => 'xendit_qris',
            'nama' => 'QRIS',
            'aktif' => true,
        ]);

        $produk = Produk::query()->create([
            'nama' => 'Nasi Goreng Spesial',
            'harga' => 22000,
            'kategori' => 'Makanan',
            'stok' => 10,
            'tersedia' => true,
        ]);

        Keranjang::query()->create([
            'pelanggan_id' => $pelanggan->id,
            'produk_id' => $produk->id,
            'jumlah' => 2,
        ]);

        return [
            'headers' => ['Authorization' => 'Bearer '.$token],
            'toko' => $toko,
            'kurir' => $kurir,
            'produk' => $produk,
        ];
    }

    public function test_checkout_menghitung_total_di_server_mengurangi_stok_dan_mengosongkan_keranjang(): void
    {
        $siap = $this->siapkanDataDasar();
        $uuid = (string) Str::uuid();

        $respons = $this->postJson('/api/checkout', [
            'nama_penerima' => 'Bagus',
            'alamat_penerima' => 'Jl. Veteran No. 10',
            'kurir_id' => $siap['kurir']->id,
            'metode_pembayaran' => 'xendit_qris',
            // Upaya manipulasi dari klien harus diabaikan oleh server
            'total' => 100,
        ], [...$siap['headers'], 'X-Kunci-Idempoten' => $uuid]);

        $respons->assertCreated()
            ->assertJsonPath('data.subtotal', 44000)
            ->assertJsonPath('data.ongkos_kirim', 6000)
            ->assertJsonPath('data.total', 50000)
            ->assertJsonPath('data.status', 'menunggu_pembayaran');

        $siap['produk']->refresh();
        $this->assertSame(8, $siap['produk']->stok);
        $this->assertSame(0, Keranjang::query()->count());
    }

    public function test_checkout_ditolak_409_saat_toko_tutup(): void
    {
        $siap = $this->siapkanDataDasar(tutupManual: true);

        $this->postJson('/api/checkout', [
            'nama_penerima' => 'Bagus',
            'alamat_penerima' => 'Jl. Veteran No. 10',
            'kurir_id' => $siap['kurir']->id,
            'metode_pembayaran' => 'xendit_qris',
        ], [...$siap['headers'], 'X-Kunci-Idempoten' => (string) Str::uuid()])
            ->assertStatus(409)
            ->assertJsonPath('data.alasan', 'toko_tutup');

        $siap['produk']->refresh();
        $this->assertSame(10, $siap['produk']->stok);
    }

    public function test_kunci_idempoten_ganda_mengembalikan_pesanan_yang_sama(): void
    {
        $siap = $this->siapkanDataDasar();
        $uuid = (string) Str::uuid();
        $headers = [...$siap['headers'], 'X-Kunci-Idempoten' => $uuid];

        $payload = [
            'nama_penerima' => 'Bagus',
            'alamat_penerima' => 'Jl. Veteran No. 10',
            'kurir_id' => $siap['kurir']->id,
            'metode_pembayaran' => 'xendit_qris',
        ];

        $pertama = $this->postJson('/api/checkout', $payload, $headers)->assertCreated();
        $kedua = $this->postJson('/api/checkout', $payload, $headers);

        $this->assertContains($kedua->getStatusCode(), [200, 201]);
        $this->assertSame($pertama->json('data.id'), $kedua->json('data.id'));

        $siap['produk']->refresh();
        $this->assertSame(8, $siap['produk']->stok);
    }

    public function test_pembatalan_mengembalikan_stok_dan_transisi_tidak_sah_ditolak_409(): void
    {
        $siap = $this->siapkanDataDasar();
        $checkout = $this->postJson('/api/checkout', [
            'nama_penerima' => 'Bagus',
            'alamat_penerima' => 'Jl. Veteran No. 10',
            'kurir_id' => $siap['kurir']->id,
            'metode_pembayaran' => 'xendit_qris',
        ], [...$siap['headers'], 'X-Kunci-Idempoten' => (string) Str::uuid()])->assertCreated();

        $pesananId = (int) $checkout->json('data.id');

        // Transisi langsung menunggu_pembayaran -> dikirim dilarang (409)
        $this->patchJson('/api/pesanan/'.$pesananId.'/status', [
            'status' => 'dikirim',
        ], $siap['headers'])->assertStatus(409);

        // Pembatalan oleh pelanggan sah & mengembalikan stok
        $this->patchJson('/api/pesanan/'.$pesananId.'/status', [
            'status' => 'dibatalkan',
        ], $siap['headers'])
            ->assertOk()
            ->assertJsonPath('data.status', 'dibatalkan');

        $siap['produk']->refresh();
        $this->assertSame(10, $siap['produk']->stok);
    }

    public function test_ongkir_kurir_dan_checkout_dihitung_berdasarkan_jarak_koordinat(): void
    {
        $siap = $this->siapkanDataDasar();

        $kurirSedang = Kurir::query()->create([
            'nama' => 'Kurir Kota',
            'wilayah' => 'Kota Malang',
            'tarif' => 12000,
            'aktif' => true,
        ]);
        $kurirJauh = Kurir::query()->create([
            'nama' => 'Kurir Kabupaten',
            'wilayah' => 'Kabupaten Malang',
            'tarif' => 20000,
            'aktif' => true,
        ]);

        // Dekat toko (-7.9666, 112.6326): jarak ~0 km -> tarif minimum 5000 & disarankan kurir termurah
        $resDekat = $this->getJson('/api/kurir?latitude=-7.9666&longitude=112.6326', $siap['headers'])
            ->assertOk()
            ->assertJsonPath('data.0.jarak_km', 0)
            ->assertJsonPath('data.0.ongkos_kirim', 5000)
            ->assertJsonPath('data.0.disarankan', true);

        $this->assertFalse((bool) $resDekat->json('data.2.disarankan'));

        // Jauh dari toko (~5 km lurus -> ~6.3 km jalan -> ongkir > tarif minimum)
        $resJauh = $this->getJson('/api/kurir?latitude=-8.0116&longitude=112.6326', $siap['headers'])
            ->assertOk();
        $ongkirJauh = (int) $resJauh->json('data.0.ongkos_kirim');
        $jarakJauh = (float) $resJauh->json('data.0.jarak_km');
        $this->assertGreaterThan(2.0, $jarakJauh);
        $this->assertGreaterThan(5000, $ongkirJauh);
        $this->assertTrue((bool) $resJauh->json('data.1.disarankan'));

        // Ringkasan keranjang & checkout memakai ongkos kirim berbasis jarak yang sama
        $this->getJson(
            '/api/keranjang?kurir_id='.$kurirSedang->id.'&latitude=-8.0116&longitude=112.6326',
            $siap['headers'],
        )->assertOk()
            ->assertJsonPath('data.ringkasan.ongkos_kirim', $ongkirJauh)
            ->assertJsonPath('data.ringkasan.jarak_km', $jarakJauh)
            ->assertJsonPath('data.ringkasan.total', 44000 + $ongkirJauh);

        $this->postJson('/api/checkout', [
            'nama_penerima' => 'Bagus',
            'alamat_penerima' => 'Jl. Raya Kepanjen',
            'latitude' => -8.0116,
            'longitude' => 112.6326,
            'kurir_id' => $kurirJauh->id,
            'metode_pembayaran' => 'xendit_qris',
        ], [...$siap['headers'], 'X-Kunci-Idempoten' => (string) Str::uuid()])
            ->assertCreated()
            ->assertJsonPath('data.ongkos_kirim', $ongkirJauh)
            ->assertJsonPath('data.total', 44000 + $ongkirJauh);
    }
}
