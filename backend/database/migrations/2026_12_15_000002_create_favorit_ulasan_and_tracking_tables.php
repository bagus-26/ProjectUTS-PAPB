<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('favorit_produk', function (Blueprint $table) {
            $table->id();
            $table->foreignId('pelanggan_id')->constrained('pelanggan')->cascadeOnDelete();
            $table->foreignId('produk_id')->constrained('produk')->cascadeOnDelete();
            $table->timestamps();

            $table->unique(['pelanggan_id', 'produk_id']);
        });

        Schema::create('ulasan_produk', function (Blueprint $table) {
            $table->id();
            $table->foreignId('pelanggan_id')->constrained('pelanggan')->cascadeOnDelete();
            $table->foreignId('produk_id')->constrained('produk')->cascadeOnDelete();
            $table->foreignId('pesanan_id')->nullable()->constrained('pesanan')->nullOnDelete();
            $table->unsignedTinyInteger('rating');
            $table->string('komentar', 500)->nullable();
            $table->timestamps();

            $table->unique(['pelanggan_id', 'produk_id', 'pesanan_id']);
        });

        Schema::table('pesanan', function (Blueprint $table) {
            $table->string('kurir_nama_petugas', 80)->nullable()->after('kurir_id');
            $table->string('kurir_telepon', 30)->nullable()->after('kurir_nama_petugas');
            $table->decimal('kurir_latitude', 10, 7)->nullable()->after('kurir_telepon');
            $table->decimal('kurir_longitude', 10, 7)->nullable()->after('kurir_latitude');
            $table->unsignedSmallInteger('estimasi_tiba_menit')->nullable()->after('kurir_longitude');
            $table->timestamp('dikirim_at')->nullable()->after('dibayar_pada');
            $table->timestamp('selesai_at')->nullable()->after('dikirim_at');
        });
    }

    public function down(): void
    {
        Schema::table('pesanan', function (Blueprint $table) {
            $table->dropColumn([
                'kurir_nama_petugas',
                'kurir_telepon',
                'kurir_latitude',
                'kurir_longitude',
                'estimasi_tiba_menit',
                'dikirim_at',
                'selesai_at',
            ]);
        });

        Schema::dropIfExists('ulasan_produk');
        Schema::dropIfExists('favorit_produk');
    }
};
