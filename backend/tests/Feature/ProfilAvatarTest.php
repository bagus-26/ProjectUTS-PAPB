<?php

namespace Tests\Feature;

use App\Models\Pelanggan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class ProfilAvatarTest extends TestCase
{
    use RefreshDatabase;

    public function test_pelanggan_dapat_mengganti_foto_profil(): void
    {
        Storage::fake('public');
        $pelanggan = $this->pelanggan('token-avatar');

        $this->post('/api/profil/avatar', [
            'avatar' => UploadedFile::fake()->createWithContent('pertama.png', $this->png()),
        ], ['Authorization' => 'Bearer token-avatar', 'Accept' => 'application/json'])
            ->assertOk()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('data.avatar', fn (string $url): bool => str_contains($url, '/storage/avatars/'));

        $pertama = $pelanggan->refresh()->getRawOriginal('avatar');
        Storage::disk('public')->assertExists($pertama);

        $this->post('/api/profil/avatar', [
            'avatar' => UploadedFile::fake()->createWithContent('kedua.png', $this->png()),
        ], ['Authorization' => 'Bearer token-avatar', 'Accept' => 'application/json'])
            ->assertOk();

        $kedua = $pelanggan->refresh()->getRawOriginal('avatar');

        $this->assertNotSame($pertama, $kedua);
        Storage::disk('public')->assertMissing($pertama);
        Storage::disk('public')->assertExists($kedua);
    }

    public function test_foto_profil_harus_berupa_gambar(): void
    {
        Storage::fake('public');
        $this->pelanggan('token-avatar');

        $this->post('/api/profil/avatar', [
            'avatar' => UploadedFile::fake()->create('catatan.txt', 10, 'text/plain'),
        ], ['Authorization' => 'Bearer token-avatar', 'Accept' => 'application/json'])
            ->assertStatus(422);

        $this->assertDatabaseCount('pelanggan', 1);
    }

    /**
     * PNG 1x1 tanpa GD agar tes tetap jalan di CI tanpa ekstensi image.
     */
    private function png(): string
    {
        return (string) base64_decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/p9sAAAAASUVORK5CYII=',
            true,
        );
    }

    private function pelanggan(string $token): Pelanggan
    {
        return Pelanggan::query()->create([
            'nama' => 'Pelanggan '.$token,
            'email' => $token.'@example.com',
            'token' => hash('sha256', $token),
        ]);
    }
}
