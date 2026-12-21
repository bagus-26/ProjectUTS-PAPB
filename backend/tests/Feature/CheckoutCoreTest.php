<?php

namespace Tests\Feature;

use App\Models\Keranjang;
use App\Models\Kurir;
use App\Models\MetodePembayaran;
use App\Models\Pelanggan;
use App\Models\Pesanan;
use App\Models\Produk;
use App\Models\Promo;
use App\Models\Toko;
use App\Models\UserVoucher;
use App\Services\PesananService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Tests\TestCase;

class CheckoutCoreTest extends TestCase
{
    use RefreshDatabase;

    private function siapkanDataDasar(
        bool $tutupManual = false,
        int $statusXendit = 200,
        ?array $responsHttp = null,
    ): array {
        config()->set('xendit.secret_key', 'xnd_development_uji_rahasia');
        Http::fake([
            '*' => Http::response(
                $responsHttp ?? [
                    'id' => 'inv_uji_123',
                    'invoice_url' => 'https://checkout.xendit.co/web/inv_uji_123',
                    'status' => 'PENDING',
                ],
                $statusXendit,
            ),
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

    public function test_checkout_tetap_sukses_jika_invoice_gagal_setelah_pesanan_disimpan(): void
    {
        $siap = $this->siapkanDataDasar(statusXendit: 500);
        $uuid = (string) Str::uuid();
        $headers = [...$siap['headers'], 'X-Kunci-Idempoten' => $uuid];
        $payload = [
            'nama_penerima' => 'Bagus',
            'alamat_penerima' => 'Jl. Veteran No. 10',
            'kurir_id' => $siap['kurir']->id,
            'metode_pembayaran' => 'xendit_qris',
        ];

        $pertama = $this->postJson('/api/checkout', $payload, $headers)
            ->assertCreated()
            ->assertJsonPath('data.peringatan_pembayaran', 'Invoice pembayaran belum tersedia. Buka kembali detail pesanan untuk mencoba lagi.');

        $kedua = $this->postJson('/api/checkout', $payload, $headers)
            ->assertCreated()
            ->assertJsonPath('data.id', $pertama->json('data.id'));

        $this->assertSame(1, Pesanan::query()->count());
        $this->assertSame(8, $siap['produk']->refresh()->stok);
    }

    public function test_checkout_menjelaskan_jika_kunci_xendit_belum_live_dan_pesanan_tetap_tersimpan(): void
    {
        $siap = $this->siapkanDataDasar(
            statusXendit: 400,
            responsHttp: [
                'error_code' => 'KEY_NOT_LIVE',
                'message' => 'API key is not live.',
            ],
        );
        $headers = [...$siap['headers'], 'X-Kunci-Idempoten' => (string) Str::uuid()];
        $payload = [
            'nama_penerima' => 'Bagus',
            'alamat_penerima' => 'Jl. Veteran No. 10',
            'kurir_id' => $siap['kurir']->id,
            'metode_pembayaran' => 'xendit_qris',
            'latitude' => -7.9912,
            'longitude' => 112.6208,
        ];

        $checkout = $this->postJson('/api/checkout', $payload, $headers)
            ->assertCreated()
            ->assertJsonPath(
                'data.peringatan_pembayaran',
                'Pembayaran online belum aktif. Pesanan sudah tersimpan; hubungi admin toko.',
            );

        $pesananId = (int) $checkout->json('data.id');

        $this->postJson('/api/pesanan/'.$pesananId.'/pembayaran', [], $headers)
            ->assertStatus(503)
            ->assertJsonPath(
                'message',
                'Pembayaran online belum aktif. Pesanan sudah tersimpan; hubungi admin toko.',
            )
            ->assertJsonPath('data.alasan', 'xendit_key_not_live');

        $this->assertDatabaseHas('pesanan', ['id' => $pesananId]);
        $this->assertSame(1, Pesanan::query()->count());
    }

    public function test_mutasi_keranjang_tambah_ubah_dan_hapus_tetap_berhasil(): void
    {
        $siap = $this->siapkanDataDasar();

        $item = $this->postJson('/api/keranjang', [
            'produk_id' => $siap['produk']->id,
            'jumlah' => 1,
        ], $siap['headers'])
            ->assertCreated()
            ->assertJsonPath('data.jumlah', 3);

        $itemId = (int) $item->json('data.id');

        $this->putJson('/api/keranjang/'.$itemId, ['jumlah' => 4], $siap['headers'])
            ->assertOk()
            ->assertJsonPath('data.jumlah', 4);

        $this->deleteJson('/api/keranjang/'.$itemId, [], $siap['headers'])
            ->assertOk();

        $this->assertSame(0, Keranjang::query()->count());
    }

    public function test_voucher_direservasi_sampai_pesanan_selesai_dan_dilepas_jika_dibatalkan(): void
    {
        $siap = $this->siapkanDataDasar();
        $pelanggan = Pelanggan::query()->firstOrFail();
        $promo = Promo::query()->create([
            'code' => 'HEMAT5000',
            'title' => 'Diskon Rp5.000',
            'description' => 'Promo uji voucher.',
            'discount_type' => 'fixed',
            'discount_value' => 5000,
            'min_order' => 0,
            'point_cost' => 0,
            'is_active' => true,
        ]);
        $voucher = UserVoucher::query()->create([
            'user_id' => $pelanggan->id,
            'promo_id' => $promo->id,
            'status' => 'active',
        ]);

        $headers = [...$siap['headers'], 'X-Kunci-Idempoten' => (string) Str::uuid()];
        $payload = [
            'nama_penerima' => 'Bagus',
            'alamat_penerima' => 'Jl. Veteran No. 10',
            'kurir_id' => $siap['kurir']->id,
            'metode_pembayaran' => 'xendit_qris',
            'user_voucher_id' => $voucher->id,
        ];

        $checkout = $this->postJson('/api/checkout', $payload, $headers)
            ->assertCreated()
            ->assertJsonPath('data.discount_amount', 5000)
            ->assertJsonPath('data.voucher.status', 'reserved');

        $voucher->refresh();
        $this->assertSame('reserved', $voucher->status);

        Keranjang::query()->create([
            'pelanggan_id' => $pelanggan->id,
            'produk_id' => $siap['produk']->id,
            'jumlah' => 1,
        ]);

        $this->postJson('/api/checkout', $payload, [
            ...$siap['headers'],
            'X-Kunci-Idempoten' => (string) Str::uuid(),
        ])
            ->assertStatus(409)
            ->assertJsonPath('data.alasan', 'voucher_tidak_aktif');

        $this->assertSame(1, Pesanan::query()->count());

        $pesananId = (int) $checkout->json('data.id');
        app(PesananService::class)->ubahStatus(
            $pesananId,
            'dibatalkan',
            $pelanggan->id,
            'pelanggan',
        );

        $this->assertSame('active', $voucher->refresh()->status);
    }

    public function test_voucher_menjadi_terpakai_saat_pesanan_selesai(): void
    {
        $siap = $this->siapkanDataDasar();
        $pelanggan = Pelanggan::query()->firstOrFail();
        $promo = Promo::query()->create([
            'code' => 'HEMAT5000',
            'title' => 'Diskon Rp5.000',
            'description' => 'Promo uji voucher.',
            'discount_type' => 'fixed',
            'discount_value' => 5000,
            'min_order' => 0,
            'point_cost' => 0,
            'is_active' => true,
        ]);
        $voucher = UserVoucher::query()->create([
            'user_id' => $pelanggan->id,
            'promo_id' => $promo->id,
            'status' => 'active',
        ]);

        $checkout = $this->postJson('/api/checkout', [
            'nama_penerima' => 'Bagus',
            'alamat_penerima' => 'Jl. Veteran No. 10',
            'kurir_id' => $siap['kurir']->id,
            'metode_pembayaran' => 'xendit_qris',
            'user_voucher_id' => $voucher->id,
        ], [...$siap['headers'], 'X-Kunci-Idempoten' => (string) Str::uuid()])
            ->assertCreated();

        $pesananId = (int) $checkout->json('data.id');
        $pesananService = app(PesananService::class);

        foreach (['dibayar', 'diproses', 'dikirim', 'selesai'] as $status) {
            $pesananService->ubahStatus($pesananId, $status);
        }

        $this->assertSame('used', $voucher->refresh()->status);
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

        // Transisi operasional menunggu_pembayaran -> dikirim dilarang bagi pelanggan (403)
        $this->patchJson('/api/pesanan/'.$pesananId.'/status', [
            'status' => 'dikirim',
        ], $siap['headers'])->assertStatus(403);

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
            'nama' => 'Kurir Toko — Dalam Kota',
            'wilayah' => 'Kota Malang',
            'tarif' => 12000,
            'aktif' => true,
        ]);
        $kurirJauh = Kurir::query()->create([
            'nama' => 'Kurir Toko — Kabupaten',
            'wilayah' => 'Kabupaten Malang',
            'tarif' => 20000,
            'aktif' => true,
        ]);

        // Dekat Sukun (-7.9912, 112.6208): jarak ~0 km -> semua tersedia, tarif minimum 5000, Kurir Kampus disarankan
        $resDekat = $this->getJson('/api/kurir?latitude=-7.9912&longitude=112.6208', $siap['headers'])
            ->assertOk()
            ->assertJsonPath('data.0.jarak_km', 0)
            ->assertJsonPath('data.0.ongkos_kirim', 5000)
            ->assertJsonPath('data.0.tersedia', true)
            ->assertJsonPath('data.0.disarankan', true);

        $this->assertFalse((bool) $resDekat->json('data.2.disarankan'));

        // Lebih dari 5 km dari Sukun, masih di dalam Kota Malang (-7.9320, 112.6580):
        // Kurir Kampus dimatikan (tersedia: false), Kurir Dalam Kota disarankan
        $resLuar5Km = $this->getJson('/api/kurir?latitude=-7.9320&longitude=112.6580', $siap['headers'])
            ->assertOk();
        $ongkirLuar5Km = (int) $resLuar5Km->json('data.1.ongkos_kirim');
        $jarakLuar5Km = (float) $resLuar5Km->json('data.1.jarak_km');
        $this->assertGreaterThan(5.0, $jarakLuar5Km);
        $this->assertGreaterThan(5000, $ongkirLuar5Km);
        $this->assertFalse((bool) $resLuar5Km->json('data.0.tersedia'));
        $this->assertFalse((bool) $resLuar5Km->json('data.0.disarankan'));
        $this->assertTrue((bool) $resLuar5Km->json('data.1.tersedia'));
        $this->assertTrue((bool) $resLuar5Km->json('data.1.disarankan'));

        // Checkout memakai Kurir Kampus saat > 5 km dari Sukun ditolak 422
        $this->postJson('/api/checkout', [
            'nama_penerima' => 'Bagus',
            'alamat_penerima' => 'Jl. Soekarno Hatta, Kota Malang',
            'latitude' => -7.9320,
            'longitude' => 112.6580,
            'kurir_id' => $siap['kurir']->id,
            'metode_pembayaran' => 'xendit_qris',
        ], [...$siap['headers'], 'X-Kunci-Idempoten' => (string) Str::uuid()])
            ->assertStatus(422)
            ->assertJsonPath('data.alasan', 'kurir_tidak_tersedia');

        // Keluar kota (Kepanjen -8.1300, 112.5720): Kurir Kampus & Dalam Kota nonaktif, Kabupaten disarankan
        $resLuarKota = $this->getJson('/api/kurir?latitude=-8.1300&longitude=112.5720', $siap['headers'])
            ->assertOk();
        $ongkirLuarKota = (int) $resLuarKota->json('data.2.ongkos_kirim');
        $jarakLuarKota = (float) $resLuarKota->json('data.2.jarak_km');
        $this->assertFalse((bool) $resLuarKota->json('data.0.tersedia'));
        $this->assertFalse((bool) $resLuarKota->json('data.1.tersedia'));
        $this->assertTrue((bool) $resLuarKota->json('data.2.tersedia'));
        $this->assertTrue((bool) $resLuarKota->json('data.2.disarankan'));
        $this->assertTrue((bool) $resLuarKota->json('data.2.luar_kota'));

        // Deteksi luar kota dari teks alamat tujuan meski tanpa koordinat
        $resTeksLuarKota = $this->getJson('/api/kurir?tujuan=Jl.+Tunjungan+Surabaya', $siap['headers'])
            ->assertOk();
        $this->assertFalse((bool) $resTeksLuarKota->json('data.0.tersedia'));
        $this->assertFalse((bool) $resTeksLuarKota->json('data.1.tersedia'));
        $this->assertTrue((bool) $resTeksLuarKota->json('data.2.tersedia'));
        $this->assertTrue((bool) $resTeksLuarKota->json('data.2.disarankan'));

        // Ringkasan keranjang & checkout memakai ongkos kirim berbasis jarak yang sama
        $this->getJson(
            '/api/keranjang?kurir_id='.$kurirSedang->id.'&latitude=-7.9320&longitude=112.6580',
            $siap['headers'],
        )->assertOk()
            ->assertJsonPath('data.ringkasan.ongkos_kirim', $ongkirLuar5Km)
            ->assertJsonPath('data.ringkasan.jarak_km', $jarakLuar5Km)
            ->assertJsonPath('data.ringkasan.total', 44000 + $ongkirLuar5Km);

        $this->postJson('/api/checkout', [
            'nama_penerima' => 'Bagus',
            'alamat_penerima' => 'Jl. Raya Kepanjen',
            'latitude' => -8.1300,
            'longitude' => 112.5720,
            'kurir_id' => $kurirJauh->id,
            'metode_pembayaran' => 'xendit_qris',
        ], [...$siap['headers'], 'X-Kunci-Idempoten' => (string) Str::uuid()])
            ->assertCreated()
            ->assertJsonPath('data.ongkos_kirim', $ongkirLuarKota)
            ->assertJsonPath('data.total', 44000 + $ongkirLuarKota);
    }
}
