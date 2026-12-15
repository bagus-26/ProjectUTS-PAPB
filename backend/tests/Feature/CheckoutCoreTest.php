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
}
