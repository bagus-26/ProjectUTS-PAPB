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
        Schema::table('pelanggan', function (Blueprint $table) {
            $table->string('google_id', 64)->nullable()->unique()->after('id');
            $table->string('email')->nullable()->unique()->after('nama');
            $table->string('avatar')->nullable()->after('email');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('pelanggan', function (Blueprint $table) {
            $table->dropUnique(['google_id']);
            $table->dropUnique(['email']);
            $table->dropColumn(['google_id', 'email', 'avatar']);
        });
    }
};
