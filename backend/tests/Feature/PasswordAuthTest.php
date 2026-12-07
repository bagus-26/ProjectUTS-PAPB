<?php

namespace Tests\Feature;

use App\Models\Pelanggan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class PasswordAuthTest extends TestCase
{
    use RefreshDatabase;

    public function test_daftar_akun_membuat_pelanggan_dan_menerbitkan_token(): void
    {
        $respons = $this->postJson('/api/auth/register', [
            'nama' => 'Siti Aminah',
            'email' => 'Siti@Example.com',
            'phone' => '081234567890',
            'password' => 'rahasia123',
        ]);

        $respons->assertCreated()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('code', '201')
            ->assertJsonPath('data.pengguna.nama', 'Siti Aminah')
            ->assertJsonPath('data.pengguna.email', 'siti@example.com')
            ->assertJsonPath('data.pengguna.phone', '081234567890');

        $token = $respons->json('data.token');
        $this->assertIsString($token);

        $pelanggan = Pelanggan::query()->where('email', 'siti@example.com')->firstOrFail();
        $this->assertSame(hash('sha256', $token), $pelanggan->token);
        $this->assertTrue(Hash::check('rahasia123', $pelanggan->password));
        $this->assertNotSame('rahasia123', $pelanggan->password);

        $this->getJson('/api/auth/me', ['Authorization' => 'Bearer '.$token])
            ->assertOk()
            ->assertJsonPath('data.email', 'siti@example.com');
    }

    public function test_daftar_akun_gagal_validasi_bila_email_duplikat_atau_data_kurang(): void
    {
        Pelanggan::query()->create([
            'nama' => 'Budi',
            'email' => 'budi@example.com',
            'password' => 'rahasia123',
            'token' => hash('sha256', 'token-awal'),
        ]);

        $this->postJson('/api/auth/register', [
            'nama' => 'Bu',
            'email' => 'BUDI@example.com',
            'phone' => '0812',
            'password' => '123',
        ])->assertStatus(422)
            ->assertJsonValidationErrors(['nama', 'email', 'phone', 'password']);
    }

    public function test_login_dengan_email_dan_username_berhasil(): void
    {
        $this->postJson('/api/auth/register', [
            'nama' => 'Andi Wijaya',
            'username' => 'andi_w',
            'email' => 'andi@example.com',
            'phone' => '081298765432',
            'password' => 'sandi123',
        ])->assertCreated();

        $loginEmail = $this->postJson('/api/auth/login', [
            'identitas' => 'andi@example.com',
            'password' => 'sandi123',
        ]);

        $loginEmail->assertOk()
            ->assertJsonPath('data.pengguna.nama', 'Andi Wijaya');

        $loginUsername = $this->postJson('/api/auth/login', [
            'identitas' => 'ANDI_W',
            'password' => 'sandi123',
        ]);

        $loginUsername->assertOk()
            ->assertJsonPath('data.pengguna.email', 'andi@example.com');

        // Nama lengkap bukan identitas login karena bisa dipakai banyak akun.
        $this->postJson('/api/auth/login', [
            'identitas' => 'Andi Wijaya',
            'password' => 'sandi123',
        ])->assertStatus(401);

        $tokenBaru = $loginUsername->json('data.token');
        $this->assertNotSame($loginEmail->json('data.token'), $tokenBaru);

        $this->getJson('/api/auth/me', ['Authorization' => 'Bearer '.$tokenBaru])
            ->assertOk()
            ->assertJsonPath('data.nama', 'Andi Wijaya');
    }

    public function test_login_dengan_password_salah_ditolak_401(): void
    {
        $this->postJson('/api/auth/register', [
            'nama' => 'Andi Wijaya',
            'email' => 'andi@example.com',
            'phone' => '081298765432',
            'password' => 'sandi123',
        ])->assertCreated();

        $this->postJson('/api/auth/login', [
            'identitas' => 'andi@example.com',
            'password' => 'salah-banget',
        ])->assertStatus(401);
    }

    public function test_login_password_pada_akun_google_mengarahkan_ke_google(): void
    {
        Pelanggan::query()->create([
            'google_id' => 'google-999',
            'nama' => 'Google User',
            'email' => 'google@example.com',
            'token' => hash('sha256', 'token-google'),
        ]);

        $this->postJson('/api/auth/login', [
            'identitas' => 'google@example.com',
            'password' => 'apapun123',
        ])->assertStatus(401)
            ->assertJsonPath('message', 'Akun ini terdaftar melalui Google. Silakan login dengan Google.');
    }
}
