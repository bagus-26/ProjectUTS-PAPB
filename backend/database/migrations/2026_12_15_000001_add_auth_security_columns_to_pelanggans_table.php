<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('pelanggan', function (Blueprint $table) {
            $table->timestamp('token_expires_at')->nullable()->after('token');
            $table->unsignedSmallInteger('failed_login_attempts')->default(0)->after('password');
            $table->timestamp('locked_until')->nullable()->after('failed_login_attempts');
            $table->timestamp('email_verified_at')->nullable()->after('email');
            $table->timestamp('phone_verified_at')->nullable()->after('phone');
        });

        Schema::create('pelanggan_kode_verifikasi', function (Blueprint $table) {
            $table->id();
            $table->foreignId('pelanggan_id')->constrained('pelanggan')->cascadeOnDelete();
            $table->string('tipe', 32);
            $table->string('tujuan', 120);
            $table->string('kode_hash', 64);
            $table->timestamp('expires_at');
            $table->timestamp('used_at')->nullable();
            $table->timestamps();

            $table->index(['pelanggan_id', 'tipe']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('pelanggan_kode_verifikasi');

        Schema::table('pelanggan', function (Blueprint $table) {
            $table->dropColumn([
                'token_expires_at',
                'failed_login_attempts',
                'locked_until',
                'email_verified_at',
                'phone_verified_at',
            ]);
        });
    }
};
