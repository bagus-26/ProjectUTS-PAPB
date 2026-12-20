<?php

namespace Tests\Feature;

use App\Models\Notifikasi;
use App\Models\Pelanggan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class AuthSecurityTest extends TestCase
{
    use RefreshDatabase;

    public function test_lima_kali_gagal_login_mengunci_akun_dengan_429(): void
    {
        Pelanggan::query()->create([
            'nama' => 'Pengguna Terkunci',
            'email' => 'kunci@makanyuk.test',
            'password' => 'rahasia123',
            'token' => hash('sha256', 'token-awal'),
        ]);

        for ($i = 1; $i <= 4; $i++) {
            $this->postJson('/api/auth/login', [
                'identitas' => 'kunci@makanyuk.test',
                'password' => 'salah-banget',
            ])->assertStatus(401);
        }

        // Percobaan ke-5 mengunci akun 15 menit (429)
        $this->postJson('/api/auth/login', [
            'identitas' => 'kunci@makanyuk.test',
            'password' => 'salah-banget',
        ])->assertStatus(429);

        // Walau password benar sekalipun tetap ditolak sampai masa kunci habis
        $this->postJson('/api/auth/login', [
            'identitas' => 'kunci@makanyuk.test',
            'password' => 'rahasia123',
        ])->assertStatus(429);

        $pelanggan = Pelanggan::query()->where('email', 'kunci@makanyuk.test')->firstOrFail();
        $this->assertNotNull($pelanggan->locked_until);
        $this->assertGreaterThanOrEqual(5, $pelanggan->failed_login_attempts);
    }

    public function test_token_kedaluwarsa_ditolak_401_sementara_token_statis_null_tetap_sah(): void
    {
        Pelanggan::query()->create([
            'nama' => 'Akun Expired',
            'email' => 'expired@makanyuk.test',
            'token' => hash('sha256', 'token-expired'),
            'token_expires_at' => now()->subMinute(),
        ]);

        Pelanggan::query()->create([
            'nama' => 'Akun Seeder',
            'email' => 'seeder@makanyuk.test',
            'token' => hash('sha256', 'token-statis-seeder'),
            'token_expires_at' => null,
        ]);

        $this->getJson('/api/auth/me', ['Authorization' => 'Bearer token-expired'])
            ->assertStatus(401);

        $this->getJson('/api/auth/me', ['Authorization' => 'Bearer token-statis-seeder'])
            ->assertOk()
            ->assertJsonPath('data.email', 'seeder@makanyuk.test');
    }

    public function test_lupa_password_dan_reset_mengganti_sandi_serta_mencabut_token_lama(): void
    {
        config(['mail.default' => 'array']);
        $transport = app('mailer')->getSymfonyTransport();

        $pelanggan = Pelanggan::query()->create([
            'nama' => 'Bima',
            'email' => 'bima@makanyuk.test',
            'phone' => '081234000999',
            'password' => 'sandilama123',
            'token' => hash('sha256', 'token-lama-bima'),
            'token_expires_at' => now()->addDays(10),
        ]);

        $this->postJson('/api/auth/forgot-password', [
            'identitas' => 'bima@makanyuk.test',
        ])->assertOk();

        $pesanOtp = (string) Notifikasi::query()
            ->where('user_id', $pelanggan->id)
            ->where('tipe', 'keamanan')
            ->latest('id')
            ->value('pesan');

        $this->assertDoesNotMatchRegularExpression('/\b\d{6}\b/', $pesanOtp);

        $emailTerakhir = $transport->messages()->last();
        $this->assertNotNull($emailTerakhir);
        preg_match('/(\d{6})/', (string) $emailTerakhir->getOriginalMessage()->getTextBody(), $cocok);
        $kode = $cocok[1] ?? '';

        $this->assertSame(6, strlen($kode));

        $this->postJson('/api/auth/reset-password', [
            'identitas' => 'bima@makanyuk.test',
            'kode' => $kode,
            'password' => 'sandibaru456',
        ])->assertOk();

        $pelanggan->refresh();
        $this->assertTrue(Hash::check('sandibaru456', (string) $pelanggan->password));
        $this->assertNotSame(hash('sha256', 'token-lama-bima'), $pelanggan->token);

        // Token lama otomatis tidak berlaku
        $this->getJson('/api/auth/me', ['Authorization' => 'Bearer token-lama-bima'])
            ->assertStatus(401);

        // Login memakai password baru berhasil
        $this->postJson('/api/auth/login', [
            'identitas' => 'bima@makanyuk.test',
            'password' => 'sandibaru456',
        ])->assertOk();
    }

    public function test_verifikasi_email_dan_phone_memakai_otp(): void
    {
        config(['mail.default' => 'array']);
        $transport = app('mailer')->getSymfonyTransport();

        $token = 'token-verif-123';
        $pelanggan = Pelanggan::query()->create([
            'nama' => 'Nadia',
            'email' => 'nadia@makanyuk.test',
            'phone' => '081999888777',
            'password' => 'rahasia123',
            'token' => hash('sha256', $token),
            'token_expires_at' => now()->addDays(30),
        ]);

        $headers = ['Authorization' => 'Bearer '.$token];

        $this->postJson('/api/auth/verify/request', ['saluran' => 'email'], $headers)
            ->assertOk();

        $pesanEmail = (string) Notifikasi::query()
            ->where('user_id', $pelanggan->id)
            ->where('tipe', 'keamanan')
            ->latest('id')
            ->value('pesan');
        $this->assertDoesNotMatchRegularExpression('/\b\d{6}\b/', $pesanEmail);

        $emailPertama = $transport->messages()->last();
        $this->assertNotNull($emailPertama);
        preg_match('/(\d{6})/', (string) $emailPertama->getOriginalMessage()->getTextBody(), $cocokEmail);
        $kodeEmail = $cocokEmail[1] ?? '';

        $this->postJson('/api/auth/verify/confirm', [
            'saluran' => 'email',
            'kode' => $kodeEmail,
        ], $headers)->assertOk();

        $this->postJson('/api/auth/verify/request', ['saluran' => 'phone'], $headers)
            ->assertOk();

        $pesanPhone = (string) Notifikasi::query()
            ->where('user_id', $pelanggan->id)
            ->where('tipe', 'keamanan')
            ->latest('id')
            ->value('pesan');
        $this->assertDoesNotMatchRegularExpression('/\b\d{6}\b/', $pesanPhone);

        $emailKedua = $transport->messages()->last();
        $this->assertNotNull($emailKedua);
        preg_match('/(\d{6})/', (string) $emailKedua->getOriginalMessage()->getTextBody(), $cocokPhone);
        $kodePhone = $cocokPhone[1] ?? '';

        $this->postJson('/api/auth/verify/confirm', [
            'saluran' => 'phone',
            'kode' => $kodePhone,
        ], $headers)->assertOk();

        $pelanggan->refresh();
        $this->assertNotNull($pelanggan->email_verified_at);
        $this->assertNotNull($pelanggan->phone_verified_at);
    }
}
