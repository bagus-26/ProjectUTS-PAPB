<?php

namespace Tests\Feature;

use App\Models\Pelanggan;
use Database\Seeders\PelangganSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class GoogleAuthTest extends TestCase
{
    use RefreshDatabase;

    private const CLIENT_ID = 'client-uji.apps.googleusercontent.com';

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('services.google.client_id', self::CLIENT_ID);
        Http::preventStrayRequests();
    }

    public function test_login_google_membuat_akun_dan_menerbitkan_token(): void
    {
        $this->fakeGoogle();

        $respons = $this->postJson('/api/auth/google', ['id_token' => 'id-token-uji']);

        $respons->assertOk()
            ->assertJsonPath('data.pengguna.email', 'budi@example.com')
            ->assertJsonPath('data.pengguna.nama', 'Budi Santoso');

        $token = $respons->json('data.token');
        $this->assertIsString($token);

        $pelanggan = Pelanggan::query()->where('email', 'budi@example.com')->firstOrFail();
        $this->assertSame('sub-google-123', $pelanggan->google_id);
        $this->assertSame(hash('sha256', $token), $pelanggan->token);
        $this->assertNotSame($token, $pelanggan->token);

        $this->getJson('/api/auth/me', ['Authorization' => 'Bearer '.$token])
            ->assertOk()
            ->assertJsonPath('data.email', 'budi@example.com');
    }

    public function test_login_google_kedua_memakai_akun_yang_sama(): void
    {
        $this->fakeGoogle();

        $pertama = $this->postJson('/api/auth/google', ['id_token' => 'id-token-uji']);
        $kedua = $this->postJson('/api/auth/google', ['id_token' => 'id-token-uji']);

        $this->assertSame(1, Pelanggan::query()->count());
        $this->assertNotSame(
            $pertama->json('data.token'),
            $kedua->json('data.token'),
        );
    }

    public function test_token_google_dengan_audien_lain_ditolak(): void
    {
        $this->fakeGoogle(['aud' => 'aplikasi-lain.apps.googleusercontent.com']);

        $this->postJson('/api/auth/google', ['id_token' => 'id-token-uji'])
            ->assertStatus(401);

        $this->assertSame(0, Pelanggan::query()->count());
    }

    public function test_email_google_belum_terverifikasi_ditolak(): void
    {
        $this->fakeGoogle(['email_verified' => false]);

        $this->postJson('/api/auth/google', ['id_token' => 'id-token-uji'])
            ->assertStatus(401);
    }

    public function test_logout_mencabut_token(): void
    {
        $this->fakeGoogle();

        $token = $this->postJson('/api/auth/google', ['id_token' => 'id-token-uji'])
            ->json('data.token');

        $this->postJson('/api/auth/logout', [], ['Authorization' => 'Bearer '.$token])
            ->assertOk();

        $this->getJson('/api/auth/me', ['Authorization' => 'Bearer '.$token])
            ->assertStatus(401);
    }

    public function test_token_demo_seeder_tetap_berfungsi(): void
    {
        $this->seed(PelangganSeeder::class);

        $this->getJson('/api/auth/me', [
            'Authorization' => 'Bearer kelompok1-token-statis',
        ])->assertOk()
            ->assertJsonPath('data.nama', 'Budi Santoso');
    }

    public function test_token_tidak_valid_ditolak(): void
    {
        $this->getJson('/api/auth/me', ['Authorization' => 'Bearer token-ngawur'])
            ->assertStatus(401);
    }

    /**
     * @param  array<string, mixed>  $override
     */
    private function fakeGoogle(array $override = []): void
    {
        Http::fake(function (Request $request) use ($override) {
            $this->assertStringStartsWith(
                'https://oauth2.googleapis.com/tokeninfo',
                $request->url(),
            );

            return Http::response(array_merge([
                'iss' => 'https://accounts.google.com',
                'aud' => self::CLIENT_ID,
                'sub' => 'sub-google-123',
                'email' => 'budi@example.com',
                'email_verified' => true,
                'name' => 'Budi Santoso',
                'picture' => 'https://example.com/avatar.png',
            ], $override));
        });
    }
}
