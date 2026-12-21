<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('pesanan', function (Blueprint $table): void {
            $table->index('created_at', 'pesanan_created_at_index');
            $table->index(['status', 'created_at'], 'pesanan_status_created_at_index');
            $table->index('permintaan_batal_status', 'pesanan_permintaan_batal_status_index');
        });
    }

    public function down(): void
    {
        Schema::table('pesanan', function (Blueprint $table): void {
            $table->dropIndex('pesanan_created_at_index');
            $table->dropIndex('pesanan_status_created_at_index');
            $table->dropIndex('pesanan_permintaan_batal_status_index');
        });
    }
};
