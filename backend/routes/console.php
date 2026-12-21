<?php

use App\Models\User;
use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Artisan::command('admin:buat {--name=} {--email=} {--password=}', function (): int {
    $nama = (string) ($this->option('name') ?: $this->ask('Nama admin', 'Admin MakanYuk'));
    $email = (string) ($this->option('email') ?: $this->ask('Email admin'));
    $password = (string) ($this->option('password') ?: $this->secret('Kata sandi admin (minimal 8 karakter)'));

    if (! filter_var($email, FILTER_VALIDATE_EMAIL)) {
        $this->error('Email tidak valid.');

        return self::FAILURE;
    }

    if (strlen($password) < 8) {
        $this->error('Kata sandi minimal 8 karakter.');

        return self::FAILURE;
    }

    $admin = User::query()->firstOrNew(['email' => $email]);
    $admin->forceFill([
        'name' => $nama,
        'password' => $password,
        'is_admin' => true,
        'role' => 'admin',
        'aktif' => true,
        'email_verified_at' => now(),
    ])->save();

    $this->info("Akun admin {$admin->email} siap dipakai di /admin/login.");

    return self::SUCCESS;
})->purpose('Membuat atau mengatur ulang akun admin panel');
