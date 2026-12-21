<?php

namespace Tests\Feature;

use App\Models\Kurir;
use App\Models\MetodePembayaran;
use App\Models\Pelanggan;
use App\Models\Pesanan;
use App\Models\Toko;
use App\Models\User;
use App\Support\StatusPesanan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Tests\TestCase;

class KurirPortalTest extends TestCase
{
    use RefreshDatabase;

    private function buatDataDasar(): array
    {
        Toko::query()->create([
            'nama' => 'MakanYuk! Sukun',
            'jam_buka' => '00:00',
            'jam_tutup' => '23:59',
            'tutup_manual' => false,
        ]);

        $zonaA = Kurir::query()->create([
            'nama' => 'Kurir Zona Sukun',
            'wilayah' => 'Sukun',
            'tarif' => 5000,
            'aktif' => true,
        ]);
        $zonaB = Kurir::query()->create([
            'nama' => 'Kurir Zona Klojen',
            'wilayah' => 'Klojen',
            'tarif' => 7000,
            'aktif' => true,
        ]);

        $metode = MetodePembayaran::query()->create([
            'kode' => 'xendit_qris',
            'nama' => 'QRIS',
            'aktif' => true,
        ]);

        $pelanggan = Pelanggan::query()->create([
            'nama' => 'Pelanggan Kurir',
            'email' => 'pelanggan-kurir@makanyuk.test',
            'phone' => '081234567890',
            'password' => 'rahasia123',
            'token' => hash('sha256', 'token-kurir-test'),
            'token_expires_at' => now()->addDays(30),
        ]);

        $kurirA = User::query()->create([
            'name' => 'Petugas Sukun',
            'email' => 'kurir-sukun@makanyuk.test',
            'phone' => '081200000001',
            'password' => 'rahasia123',
            'email_verified_at' => now(),
        ]);
        $kurirA->forceFill(['role' => 'kurir', 'kurir_id' => $zonaA->id, 'aktif' => true])->save();

        $kurirB = User::query()->create([
            'name' => 'Petugas Klojen',
            'email' => 'kurir-klojen@makanyuk.test',
            'phone' => '081200000002',
            'password' => 'rahasia123',
            'email_verified_at' => now(),
        ]);
        $kurirB->forceFill(['role' => 'kurir', 'kurir_id' => $zonaB->id, 'aktif' => true])->save();

        return compact('zonaA', 'zonaB', 'metode', 'pelanggan', 'kurirA', 'kurirB');
    }

    private function buatPesanan(
        array $data,
        int $zonaId,
        int $metodeId,
        int $pelangganId,
        string $status = StatusPesanan::DIPROSES,
        ?int $kurirUserId = null,
        ?string $nomor = null,
    ): Pesanan {
        return Pesanan::query()->create([
            'nomor_pesanan' => $nomor ?? 'MY-KURIR-'.Str::upper(Str::random(6)),
            'pelanggan_id' => $pelangganId,
            'kurir_id' => $zonaId,
            'kurir_user_id' => $kurirUserId,
            'metode_pembayaran_id' => $metodeId,
            'nama_penerima' => 'Penerima '.Str::upper(Str::random(3)),
            'phone' => '081299999999',
            'alamat_penerima' => 'Jl. Uji Kurir No. 1',
            'street_address' => 'Jl. Uji Kurir No. 1',
            'region' => 'Sukun',
            'latitude' => -7.9912,
            'longitude' => 112.6208,
            'subtotal' => 25000,
            'ongkos_kirim' => 5000,
            'total' => 30000,
            'status' => $status,
            'kunci_idempoten' => (string) Str::uuid(),
        ]);
    }

    public function test_tamu_diarahkan_ke_login_kurir_dan_halaman_login_tampil(): void
    {
        $this->get('/kurir')->assertRedirect('/kurir/login');

        $this->get('/kurir/login')
            ->assertOk()
            ->assertSee('Masuk ke portal kurir');
    }

    public function test_hanya_kurir_aktif_atau_admin_yang_dapat_masuk_portal(): void
    {
        $data = $this->buatDataDasar();

        $bukanKurir = User::query()->create([
            'name' => 'Bukan Kurir',
            'email' => 'bukan-kurir@makanyuk.test',
            'password' => 'rahasia123',
            'email_verified_at' => now(),
        ]);

        $this->from('/kurir/login')
            ->post('/kurir/login', [
                'email' => $bukanKurir->email,
                'password' => 'rahasia123',
            ])
            ->assertRedirect('/kurir/login')
            ->assertSessionHasErrors('email');
        $this->assertGuest();

        $data['kurirA']->forceFill(['aktif' => false])->save();
        $this->from('/kurir/login')
            ->post('/kurir/login', [
                'email' => $data['kurirA']->email,
                'password' => 'rahasia123',
            ])
            ->assertRedirect('/kurir/login')
            ->assertSessionHasErrors('email');
        $this->assertGuest();

        $admin = User::query()->create([
            'name' => 'Admin Kurir',
            'email' => 'admin-kurir@makanyuk.test',
            'password' => 'admin12345',
            'email_verified_at' => now(),
        ]);
        $admin->forceFill(['is_admin' => true])->save();

        $this->post('/kurir/login', [
            'email' => $data['kurirB']->email,
            'password' => 'rahasia123',
        ])->assertRedirect(route('kurir.dashboard'));
        $this->assertAuthenticatedAs($data['kurirB']);
        $this->post('/kurir/logout')->assertRedirect(route('kurir.login'));
        $this->assertGuest();

        $this->post('/kurir/login', [
            'email' => $admin->email,
            'password' => 'admin12345',
        ])->assertRedirect(route('kurir.dashboard'));
        $this->assertAuthenticatedAs($admin);
    }

    public function test_dashboard_kurir_hanya_menampilkan_pesanan_zona_dan_yang_diklaim(): void
    {
        $data = $this->buatDataDasar();

        $milikZona = $this->buatPesanan($data, $data['zonaA']->id, $data['metode']->id, $data['pelanggan']->id, nomor: 'MY-KURIR-ZONA-A');
        $zonaLain = $this->buatPesanan($data, $data['zonaB']->id, $data['metode']->id, $data['pelanggan']->id, nomor: 'MY-KURIR-ZONA-B');
        $diklaimLain = $this->buatPesanan($data, $data['zonaA']->id, $data['metode']->id, $data['pelanggan']->id, kurirUserId: $data['kurirB']->id, nomor: 'MY-KURIR-CLAIM-LAIN');
        $diklaimSendiri = $this->buatPesanan($data, $data['zonaB']->id, $data['metode']->id, $data['pelanggan']->id, status: StatusPesanan::DIKIRIM, kurirUserId: $data['kurirA']->id, nomor: 'MY-KURIR-CLAIM-SENDIRI');

        $this->actingAs($data['kurirA'])
            ->get('/kurir')
            ->assertOk()
            ->assertSee('Pengantaran Saya')
            ->assertSee('MY-KURIR-ZONA-A')
            ->assertSee('MY-KURIR-CLAIM-SENDIRI')
            ->assertDontSee('MY-KURIR-ZONA-B')
            ->assertDontSee('MY-KURIR-CLAIM-LAIN');

        $this->actingAs($data['kurirA'])
            ->get('/kurir/pesanan/'.$milikZona->id)
            ->assertOk()
            ->assertSee('MY-KURIR-ZONA-A')
            ->assertSee('Mulai Antar Pesanan');

        $this->actingAs($data['kurirA'])
            ->get('/kurir/pesanan/'.$zonaLain->id)
            ->assertForbidden();

        $this->actingAs($data['kurirA'])
            ->get('/kurir/pesanan/'.$diklaimLain->id)
            ->assertForbidden();
    }

    public function test_kurir_klaim_pesanan_dan_ubah_status_dikirim_lalu_selesai(): void
    {
        $data = $this->buatDataDasar();
        $pesanan = $this->buatPesanan($data, $data['zonaA']->id, $data['metode']->id, $data['pelanggan']->id);

        // Transisi tidak sah: diproses langsung ke selesai.
        $this->actingAs($data['kurirA'])
            ->from('/kurir/pesanan/'.$pesanan->id)
            ->patch('/kurir/pesanan/'.$pesanan->id.'/status', [
                'status' => StatusPesanan::SELESAI,
            ])
            ->assertRedirect('/kurir/pesanan/'.$pesanan->id)
            ->assertSessionHas('galat');
        $this->assertSame(StatusPesanan::DIPROSES, $pesanan->refresh()->status);

        // Mulai antar: klaim pesanan dan isi petugas.
        $this->actingAs($data['kurirA'])
            ->patch('/kurir/pesanan/'.$pesanan->id.'/status', [
                'status' => StatusPesanan::DIKIRIM,
                'catatan' => 'Sudah diambil dari toko',
            ])
            ->assertRedirect(route('kurir.pesanan.show', $pesanan));

        $pesanan->refresh();
        $this->assertSame(StatusPesanan::DIKIRIM, $pesanan->status);
        $this->assertSame($data['kurirA']->id, $pesanan->kurir_user_id);
        $this->assertSame($data['kurirA']->name, $pesanan->kurir_nama_petugas);
        $this->assertSame($data['kurirA']->phone, $pesanan->kurir_telepon);
        $this->assertNotNull($pesanan->dikirim_at);

        // Transisi ganda ditolak.
        $this->actingAs($data['kurirA'])
            ->from('/kurir/pesanan/'.$pesanan->id)
            ->patch('/kurir/pesanan/'.$pesanan->id.'/status', [
                'status' => StatusPesanan::DIKIRIM,
            ])
            ->assertRedirect('/kurir/pesanan/'.$pesanan->id)
            ->assertSessionHas('galat');

        // Selesaikan pengantaran.
        $this->actingAs($data['kurirA'])
            ->patch('/kurir/pesanan/'.$pesanan->id.'/status', [
                'status' => StatusPesanan::SELESAI,
                'catatan' => 'Diterima pelanggan',
            ])
            ->assertRedirect(route('kurir.pesanan.show', $pesanan));

        $pesanan->refresh();
        $this->assertSame(StatusPesanan::SELESAI, $pesanan->status);
        $this->assertNotNull($pesanan->selesai_at);
        $this->assertDatabaseHas('riwayat_status_pesanan', [
            'pesanan_id' => $pesanan->id,
            'status_baru' => StatusPesanan::SELESAI,
            'aktor' => 'kurir',
        ]);
    }

    public function test_kurir_dapat_memperbarui_tracking_dan_tidak_bisa_menyentuh_zona_lain(): void
    {
        $data = $this->buatDataDasar();
        $pesanan = $this->buatPesanan($data, $data['zonaA']->id, $data['metode']->id, $data['pelanggan']->id);
        $pesananZonaLain = $this->buatPesanan($data, $data['zonaB']->id, $data['metode']->id, $data['pelanggan']->id);

        $this->actingAs($data['kurirA'])
            ->patch('/kurir/pesanan/'.$pesanan->id.'/tracking', [
                'kurir_latitude' => -7.9931,
                'kurir_longitude' => 112.6234,
                'estimasi_tiba_menit' => 17,
                'kurir_telepon' => '081277788899',
            ])
            ->assertRedirect(route('kurir.pesanan.show', $pesanan));

        $pesanan->refresh();
        $this->assertSame(-7.9931, $pesanan->kurir_latitude);
        $this->assertSame(112.6234, $pesanan->kurir_longitude);
        $this->assertSame(17, $pesanan->estimasi_tiba_menit);
        $this->assertSame('081277788899', $pesanan->kurir_telepon);
        $this->assertSame($data['kurirA']->id, $pesanan->kurir_user_id);
        $this->assertSame($data['kurirA']->name, $pesanan->kurir_nama_petugas);

        $this->actingAs($data['kurirA'])
            ->patch('/kurir/pesanan/'.$pesananZonaLain->id.'/tracking', [
                'kurir_latitude' => -7.99,
                'kurir_longitude' => 112.62,
                'estimasi_tiba_menit' => 10,
            ])
            ->assertForbidden();

        $this->actingAs($data['kurirA'])
            ->patch('/kurir/pesanan/'.$pesananZonaLain->id.'/status', [
                'status' => StatusPesanan::DIKIRIM,
            ])
            ->assertForbidden();
    }

    public function test_admin_tanpa_zona_dapat_melihat_pesanan_aktif_yang_belum_diklaim(): void
    {
        $data = $this->buatDataDasar();
        $pesanan = $this->buatPesanan($data, $data['zonaA']->id, $data['metode']->id, $data['pelanggan']->id, nomor: 'MY-KURIR-ADMIN-VIEW');

        $admin = User::query()->create([
            'name' => 'Admin Portal Kurir',
            'email' => 'admin-portal-kurir@makanyuk.test',
            'password' => 'admin12345',
            'email_verified_at' => now(),
        ]);
        $admin->forceFill(['is_admin' => true])->save();

        $this->actingAs($admin)
            ->get('/kurir')
            ->assertOk()
            ->assertSee('MY-KURIR-ADMIN-VIEW');

        $this->actingAs($admin)
            ->get('/kurir/pesanan/'.$pesanan->id)
            ->assertOk()
            ->assertSee('MY-KURIR-ADMIN-VIEW');
    }
}
