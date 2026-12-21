<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Seeder;

class AdminSeeder extends Seeder
{
    /**
     * Run the database seeds.
     */
    public function run(): void
    {
        $admin = User::query()->firstOrNew(['email' => 'admin@makanyuk.test']);
        $admin->forceFill([
            'name' => 'Admin MakanYuk',
            'password' => 'admin12345',
            'is_admin' => true,
            'role' => 'admin',
            'aktif' => true,
            'email_verified_at' => now(),
        ])->save();
    }
}
