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
        Schema::table('produk', function (Blueprint $table): void {
            $table->boolean('penawaran_spesial')->default(false)->after('waktu_persiapan_menit');
            $table->string('label_penawaran', 60)->nullable()->after('penawaran_spesial');
            $table->unsignedTinyInteger('diskon_persen')->nullable()->after('label_penawaran');
            $table->string('teks_penawaran', 140)->nullable()->after('diskon_persen');
            $table->string('gambar', 255)->nullable()->after('teks_penawaran');

            $table->index('penawaran_spesial');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('produk', function (Blueprint $table): void {
            $table->dropIndex(['penawaran_spesial']);
            $table->dropColumn([
                'penawaran_spesial',
                'label_penawaran',
                'diskon_persen',
                'teks_penawaran',
                'gambar',
            ]);
        });
    }
};
