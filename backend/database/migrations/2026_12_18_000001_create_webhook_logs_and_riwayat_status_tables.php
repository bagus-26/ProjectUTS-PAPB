<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::create('webhook_logs', function (Blueprint $table): void {
            $table->id();
            $table->string('provider', 30)->default('xendit');
            $table->string('event_id', 120)->nullable()->index();
            $table->string('external_id', 120)->nullable()->index();
            $table->foreignId('pesanan_id')->nullable()->constrained('pesanan')->nullOnDelete();
            $table->string('status_transaksi', 40)->nullable();
            $table->boolean('signature_valid')->default(false)->index();
            $table->boolean('duplikat')->default(false)->index();
            $table->boolean('diproses')->default(false);
            $table->unsignedSmallInteger('http_status')->default(200);
            $table->string('catatan', 255)->nullable();
            $table->string('ip_pengirim', 64)->nullable();
            $table->json('payload')->nullable();
            $table->timestamps();
        });

        Schema::create('riwayat_status_pesanan', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('pesanan_id')->constrained('pesanan')->cascadeOnDelete();
            $table->string('status_lama', 40)->nullable();
            $table->string('status_baru', 40);
            $table->string('aktor', 60)->default('sistem');
            $table->string('catatan', 255)->nullable();
            $table->timestamp('created_at')->nullable()->index();
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('riwayat_status_pesanan');
        Schema::dropIfExists('webhook_logs');
    }
};
