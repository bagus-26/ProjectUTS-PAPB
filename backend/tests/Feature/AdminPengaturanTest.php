<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class AdminPengaturanTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_dapat_membuka_pengaturan_dan_mengganti_sandi(): void
    {
        $admin = $this->admin();

        $this->actingAs($admin)
            ->get('/admin/pengaturan')
            ->assertOk()
            ->assertSee('Pengaturan Admin');

        $this->actingAs($admin)
            ->put('/admin/pengaturan/sandi', [
                'password_lama' => 'admin12345',
                'password' => 'sandiBaru123',
                'password_confirmation' => 'sandiBaru123',
            ])
            ->assertRedirect('/admin/pengaturan');

        $this->assertTrue(Hash::check('sandiBaru123', $admin->fresh()->password));
    }

    public function test_bukan_admin_tidak_bisa_membuka_pengaturan(): void
    {
        $pengguna = User::query()->create([
            'name' => 'Pelanggan',
            'email' => 'pelanggan@example.com',
            'password' => 'rahasia123',
            'is_admin' => false,
        ]);

        $this->actingAs($pengguna)
            ->get('/admin/pengaturan')
            ->assertForbidden();
    }

    private function admin(): User
    {
        $admin = User::query()->create([
            'name' => 'Admin Uji',
            'email' => 'admin-uji@example.com',
            'password' => 'admin12345',
        ]);
        $admin->forceFill(['is_admin' => true])->save();

        return $admin;
    }
}
