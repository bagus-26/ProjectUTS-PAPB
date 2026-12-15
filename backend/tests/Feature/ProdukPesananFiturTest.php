<?php

namespace Tests\Feature;

use App\Models\Kurir;
use App\Models\MetodePembayaran;
use App\Models\Pelanggan;
use App\Models\Pesanan;
use App\Models\Produk;
use App\Models\Toko;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Tests\TestCase;

class ProdukPesananFiturTest extends TestCase
{
    use RefreshDatabase;

    private function buatPelanggan(string $token = 'token-fitur-1'): Pelanggan
    {
        return Pelanggan::query()->create([
            'nama' => 'Rina',
            'email' => 'rina@makanyuk.test',
            'phone' => '081234111222',
            'password' => 'rahasia123',
            'token' => hash('sha256', $token),
            'token_expires_at' => now()->addDays(30),
        ]);
    }

    public function test_pagination_produk_dan_kompatibilitas_tanpa_pagination(): void
    {
        $pelanggan = $this->buatPelanggan();
        $headers = ['Authorization' => 'Bearer token-fitur-1'];

        for ($i = 1; $i <= 5; $i++) {
            Produk::query()->create([
                'nama' => 'Menu Uji '.$i,
                'harga' => 15000 + $i * 1000,
                'kategori' => 'Makanan',
                'stok' => 10,
                'tersedia' => true,
            ]);
        }

        // Tanpa pagination: seluruh 5 produk langsung di data, tanpa meta wajib
        $this->getJson('/api/produk', $headers)
            ->assertOk()
            ->assertJsonCount(5, 'data')
            ->assertJsonMissingPath('meta');

        // Dengan ?halaman=1&per_halaman=2: kembalikan 2 item + meta pagination
        $this->getJson('/api/produk?halaman=1&per_halaman=2', $headers)
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('meta.halaman', 1)
            ->assertJsonPath('meta.per_halaman', 2)
            ->assertJsonPath('meta.total', 5)
            ->assertJsonPath('meta.total_halaman', 3)
            ->assertJsonPath('meta.ada_halaman_berikutnya', true);
    }

    public function test_favorit_dan_ulasan_produk_tersimpan_serta_hitung_rating(): void
    {
        $this->buatPelanggan();
        $headers = ['Authorization' => 'Bearer token-fitur-1'];

        $produk = Produk::query()->create([
            'nama' => 'Ayam Bakar Madu',
            'harga' => 28000,
            'kategori' => 'Makanan',
            'stok' => 12,
            'tersedia' => true,
        ]);

        // Favorit CRUD
        $this->postJson('/api/favorit/'.$produk->id, [], $headers)->assertCreated();
        $this->getJson('/api/favorit', $headers)
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $produk->id);

        // Ulasan
        $this->postJson('/api/produk/'.$produk->id.'/ulasan', [
            'rating' => 5,
            'komentar' => 'Bumbu meresap banget',
        ], $headers)->assertCreated()
            ->assertJsonPath('data.rating', 5);

        $this->getJson('/api/produk/'.$produk->id.'/ulasan', $headers)
            ->assertOk()
            ->assertJsonPath('data.rating_rata_rata', 5)
            ->assertJsonPath('data.jumlah_ulasan', 1)
            ->assertJsonPath('data.ulasan.0.komentar', 'Bumbu meresap banget');

        $this->deleteJson('/api/favorit/'.$produk->id, [], $headers)->assertOk();
        $this->getJson('/api/favorit', $headers)
            ->assertOk()
            ->assertJsonCount(0, 'data');
    }

    public function test_pagination_pesanan_tracking_dan_laporan_admin(): void
    {
        $pelanggan = $this->buatPelanggan();
        $headers = ['Authorization' => 'Bearer token-fitur-1'];

        Toko::query()->create([
            'nama' => 'Warung Uji',
            'jam_buka' => '08:00',
            'jam_tutup' => '21:00',
            'tutup_manual' => false,
        ]);
        $kurir = Kurir::query()->create([
            'nama' => 'Kurir Kampus',
            'wilayah' => 'Malang',
            'tarif' => 5000,
            'aktif' => true,
        ]);
        $metode = MetodePembayaran::query()->create([
            'kode' => 'xendit_qris',
            'nama' => 'QRIS',
            'aktif' => true,
        ]);

        $pesananList = [];
        for ($i = 1; $i <= 3; $i++) {
            $pesananList[] = Pesanan::query()->create([
                'nomor_pesanan' => 'MY-20261215-000'.$i,
                'kunci_idempoten' => (string) Str::uuid(),
                'pelanggan_id' => $pelanggan->id,
                'kurir_id' => $kurir->id,
                'metode_pembayaran_id' => $metode->id,
                'nama_penerima' => 'Rina',
                'alamat_penerima' => 'Jl. Ijen No. '.$i,
                'latitude' => -7.9666,
                'longitude' => 112.6326,
                'subtotal' => 25000,
                'ongkos_kirim' => 5000,
                'total' => 30000,
                'status' => $i === 1 ? 'dikirim' : 'selesai',
            ]);
        }

        // Pagination pesanan
        $this->getJson('/api/pesanan?halaman=1&per_halaman=2', $headers)
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('meta.total', 3)
            ->assertJsonPath('meta.ada_halaman_berikutnya', true);

        // Tracking API
        $pesananAktif = $pesananList[0];
        $this->getJson('/api/pesanan/'.$pesananAktif->id.'/tracking', $headers)
            ->assertOk()
            ->assertJsonPath('data.status', 'dikirim')
            ->assertJsonPath('data.nomor_pesanan', 'MY-20261215-0001');

        // Admin ekspor CSV, laporan cetak HTML, dan update tracking kurir
        $admin = User::query()->create([
            'name' => 'Admin Uji',
            'email' => 'admin@makanyuk.test',
            'password' => 'admin12345',
            'is_admin' => true,
            'email_verified_at' => now(),
        ]);

        $this->actingAs($admin)
            ->patch('/admin/pesanan/'.$pesananAktif->id.'/tracking', [
                'kurir_nama_petugas' => 'Mas Joko',
                'kurir_telepon' => '08123456789',
                'kurir_latitude' => -7.9712,
                'kurir_longitude' => 112.6301,
                'estimasi_tiba_menit' => 12,
            ])->assertRedirect();

        $pesananAktif->refresh();
        $this->assertSame('Mas Joko', $pesananAktif->kurir_nama_petugas);
        $this->assertSame(12, $pesananAktif->estimasi_tiba_menit);

        $csv = $this->actingAs($admin)->get('/admin/pesanan/ekspor/csv');
        $csv->assertOk();
        $this->assertStringContainsString('text/csv', (string) $csv->headers->get('Content-Type'));

        $this->actingAs($admin)
            ->get('/admin/pesanan/ekspor/laporan')
            ->assertOk()
            ->assertSee('Laporan Penjualan MakanYuk!')
            ->assertSee('MY-20261215-0001');
    }
}
