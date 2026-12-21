<?php

namespace Tests\Feature;

use App\Models\Kurir;
use App\Models\MetodePembayaran;
use App\Models\Pelanggan;
use App\Models\Pesanan;
use App\Models\Produk;
use App\Models\Toko;
use App\Models\User;
use App\Support\JamOperasiToko;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Storage;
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
            'email_verified_at' => now(),
        ]);
        $admin->forceFill(['is_admin' => true])->save();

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

    public function test_admin_tambah_dan_toggle_menu_penawaran_spesial_sinkron_ke_api_pelanggan(): void
    {
        Storage::fake('public');
        $this->buatPelanggan();
        $headers = ['Authorization' => 'Bearer token-fitur-1'];

        $admin = User::query()->create([
            'name' => 'Admin Spesial',
            'email' => 'admin-spesial@makanyuk.test',
            'password' => 'admin12345',
            'email_verified_at' => now(),
        ]);
        $admin->forceFill(['is_admin' => true])->save();

        $this->actingAs($admin)
            ->post('/admin/produk', [
                'nama' => 'Paket Hemat Sukun',
                'harga' => 19000,
                'kategori' => 'Makanan',
                'stok' => 15,
                'tersedia' => '1',
                'bisa_pedas' => '1',
                'waktu_persiapan_menit' => 12,
                'penawaran_spesial' => '1',
                'label_penawaran' => 'DISKON 35%',
                'diskon_persen' => 35,
                'teks_penawaran' => 'Khusus menu baru minggu ini',
                'gambar' => UploadedFile::fake()->createWithContent(
                    'spesial.png',
                    (string) base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='),
                ),
            ])
            ->assertRedirect(route('admin.produk.index'));

        $produk = Produk::query()->where('nama', 'Paket Hemat Sukun')->firstOrFail();
        $this->assertTrue($produk->penawaran_spesial);
        $this->assertSame('DISKON 35%', $produk->label_penawaran);
        $this->assertSame(35, $produk->diskon_persen);
        $this->assertNotNull($produk->gambar_mime);
        $this->assertNotEmpty($produk->gambar_data);

        $this->get('/api/produk/'.$produk->id.'/gambar')
            ->assertOk()
            ->assertHeader('Content-Type', 'image/png');

        $this->getJson('/api/produk?penawaran_spesial=1', $headers)
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.nama', 'Paket Hemat Sukun')
            ->assertJsonPath('data.0.penawaran_spesial', true)
            ->assertJsonPath('data.0.label_penawaran', 'DISKON 35%')
            ->assertJsonPath('data.0.diskon_persen', 35)
            ->assertJsonPath('data.0.teks_penawaran', 'Khusus menu baru minggu ini')
            ->assertJsonPath('data.0.gambar_url', url('/api/produk/'.$produk->id.'/gambar').'?v='.$produk->updated_at->timestamp);

        $this->actingAs($admin)
            ->patch('/admin/produk/'.$produk->id.'/penawaran-spesial', [
                'penawaran_spesial' => '0',
            ])
            ->assertRedirect();

        $this->getJson('/api/produk?penawaran_spesial=1', $headers)
            ->assertOk()
            ->assertJsonCount(0, 'data');
    }

    public function test_ulasan_foto_dan_video_tersimpan_dan_tampil_pada_daftar_pesanan(): void
    {
        $pelanggan = $this->buatPelanggan();
        $headers = ['Authorization' => 'Bearer token-fitur-1'];

        $kurir = Kurir::query()->create([
            'nama' => 'Kurir Kampus',
            'wilayah' => 'Sukun',
            'tarif' => 5000,
            'aktif' => true,
        ]);
        $metode = MetodePembayaran::query()->create([
            'kode' => 'xendit_qris',
            'nama' => 'QRIS',
            'aktif' => true,
        ]);
        $produk = Produk::query()->create([
            'nama' => 'Mie Goreng Spesial',
            'harga' => 18000,
            'kategori' => 'Makanan',
            'stok' => 10,
            'tersedia' => true,
        ]);
        $pesanan = Pesanan::query()->create([
            'nomor_pesanan' => 'MY-20261219-0099',
            'kunci_idempoten' => (string) Str::uuid(),
            'pelanggan_id' => $pelanggan->id,
            'kurir_id' => $kurir->id,
            'metode_pembayaran_id' => $metode->id,
            'nama_penerima' => 'Rina',
            'alamat_penerima' => 'Jl. Sukun No. 1',
            'subtotal' => 18000,
            'ongkos_kirim' => 5000,
            'total' => 23000,
            'status' => 'selesai',
        ]);
        $pesanan->detail()->create([
            'produk_id' => $produk->id,
            'nama_produk' => $produk->nama,
            'harga_dasar' => 18000,
            'tambahan_harga' => 0,
            'harga_satuan' => 18000,
            'jumlah' => 1,
            'subtotal' => 18000,
        ]);

        $pngBytes = (string) base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
        $mp4Bytes = "\x00\x00\x00\x18ftypmp42\x00\x00\x00\x00mp42isom";

        $res = $this->post('/api/produk/'.$produk->id.'/ulasan', [
            'rating' => 5,
            'komentar' => 'Mantap banget dengan foto dan video!',
            'pesanan_id' => $pesanan->id,
            'foto' => UploadedFile::fake()->createWithContent('makan.png', $pngBytes),
            'video' => UploadedFile::fake()->createWithContent('review.mp4', $mp4Bytes),
        ], [...$headers, 'Accept' => 'application/json'])
            ->assertCreated();

        $ulasanId = (int) $res->json('data.id');
        $this->assertNotNull($res->json('data.foto_url'));
        $this->assertNotNull($res->json('data.video_url'));

        // Public endpoints untuk foto & video tanpa Bearer token
        $this->get('/api/ulasan/'.$ulasanId.'/foto')->assertOk();
        $this->get('/api/ulasan/'.$ulasanId.'/video')->assertOk();

        // Daftar pesanan (Riwayat Pesanan) memuat items dan ulasan_saya
        $this->getJson('/api/pesanan?halaman=1&per_halaman=15', $headers)
            ->assertOk()
            ->assertJsonPath('data.0.items.0.nama_produk', 'Mie Goreng Spesial')
            ->assertJsonPath('data.0.items.0.ulasan_saya.rating', 5)
            ->assertJsonPath('data.0.items.0.ulasan_saya.komentar', 'Mantap banget dengan foto dan video!');
    }

    public function test_endpoint_toko_mengembalikan_jam_operasional_dari_admin(): void
    {
        Toko::query()->create([
            'nama' => 'MakanYuk! Sukun',
            'jam_buka' => '09:30',
            'jam_tutup' => '22:00',
            'tutup_manual' => false,
        ]);

        $this->getJson('/api/toko')
            ->assertOk()
            ->assertJsonPath('data.nama', 'MakanYuk! Sukun')
            ->assertJsonPath('data.jam_buka', '09:30')
            ->assertJsonPath('data.jam_tutup', '22:00')
            ->assertJsonPath('data.tutup_manual', false);

        // Cache bersama tidak boleh menyimpan objek Eloquent karena Laravel
        // menolak unserialisasi objek (`cache.serializable_classes` false).
        $tersimpan = Cache::get(JamOperasiToko::KUNCI_CACHE);
        $this->assertIsArray($tersimpan);
        $this->assertSame('MakanYuk! Sukun', $tersimpan['nama'] ?? null);
        $this->getJson('/api/toko')->assertOk()->assertJsonPath('data.nama', 'MakanYuk! Sukun');
    }
}
