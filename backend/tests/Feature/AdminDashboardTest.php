<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminDashboardTest extends TestCase
{
    use RefreshDatabase;

    public function test_dashboard_menampilkan_grafik_dan_stok_menipis(): void
    {
        $admin = User::query()->create([
            'name' => 'Admin Uji',
            'email' => 'admin-dashboard@example.com',
            'password' => 'admin12345',
        ]);
        $admin->forceFill(['is_admin' => true])->save();

        $this->actingAs($admin)
            ->get('/admin')
            ->assertOk()
            ->assertSee('Pendapatan 7 Hari Terakhir')
            ->assertSee('Stok Menipis');
    }
}
