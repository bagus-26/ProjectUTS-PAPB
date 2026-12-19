<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('ulasan_produk', function (Blueprint $table) {
            $table->longText('video')->nullable()->after('foto_mime');
            $table->string('video_mime', 60)->nullable()->after('video');
        });
    }

    public function down(): void
    {
        Schema::table('ulasan_produk', function (Blueprint $table) {
            $table->dropColumn(['video', 'video_mime']);
        });
    }
};
