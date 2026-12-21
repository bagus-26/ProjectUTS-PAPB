<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table): void {
            if (! Schema::hasColumn('users', 'role')) {
                $table->string('role', 20)->default('pelanggan')->after('is_admin');
            }
            if (! Schema::hasColumn('users', 'phone')) {
                $table->string('phone', 30)->nullable()->after('email');
            }
            if (! Schema::hasColumn('users', 'kurir_id')) {
                $table->foreignId('kurir_id')->nullable()->after('role')->constrained('kurir')->nullOnDelete();
            }
            if (! Schema::hasColumn('users', 'aktif')) {
                $table->boolean('aktif')->default(true)->after('kurir_id');
            }
        });

        DB::table('users')
            ->where('is_admin', true)
            ->update(['role' => 'admin', 'aktif' => true]);

        Schema::table('produk', function (Blueprint $table): void {
            if (! Schema::hasColumn('produk', 'gambar_data')) {
                $table->mediumText('gambar_data')->nullable()->after('gambar');
            }
            if (! Schema::hasColumn('produk', 'gambar_mime')) {
                $table->string('gambar_mime', 60)->nullable()->after('gambar_data');
            }
        });

        Schema::table('pesanan', function (Blueprint $table): void {
            if (! Schema::hasColumn('pesanan', 'kurir_user_id')) {
                $table->foreignId('kurir_user_id')->nullable()->after('kurir_id')->constrained('users')->nullOnDelete();
            }
            if (! Schema::hasColumn('pesanan', 'permintaan_batal_pada')) {
                $table->timestamp('permintaan_batal_pada')->nullable()->after('dibatalkan_pada');
            }
            if (! Schema::hasColumn('pesanan', 'permintaan_batal_alasan')) {
                $table->string('permintaan_batal_alasan', 500)->nullable()->after('permintaan_batal_pada');
            }
            if (! Schema::hasColumn('pesanan', 'permintaan_batal_rekening')) {
                $table->string('permintaan_batal_rekening', 150)->nullable()->after('permintaan_batal_alasan');
            }
            if (! Schema::hasColumn('pesanan', 'permintaan_batal_status')) {
                $table->string('permintaan_batal_status', 20)->nullable()->after('permintaan_batal_rekening');
            }
            if (! Schema::hasColumn('pesanan', 'permintaan_batal_catatan_admin')) {
                $table->string('permintaan_batal_catatan_admin', 500)->nullable()->after('permintaan_batal_status');
            }
            if (! Schema::hasColumn('pesanan', 'refund_status')) {
                $table->string('refund_status', 30)->nullable()->index()->after('permintaan_batal_catatan_admin');
            }
            if (! Schema::hasColumn('pesanan', 'refund_amount')) {
                $table->unsignedInteger('refund_amount')->nullable()->after('refund_status');
            }
            if (! Schema::hasColumn('pesanan', 'refund_method')) {
                $table->string('refund_method', 40)->nullable()->after('refund_amount');
            }
            if (! Schema::hasColumn('pesanan', 'xendit_refund_id')) {
                $table->string('xendit_refund_id', 100)->nullable()->after('refund_method');
            }
            if (! Schema::hasColumn('pesanan', 'refund_rekening_tujuan')) {
                $table->string('refund_rekening_tujuan', 150)->nullable()->after('xendit_refund_id');
            }
            if (! Schema::hasColumn('pesanan', 'refund_failure_reason')) {
                $table->string('refund_failure_reason', 255)->nullable()->after('refund_rekening_tujuan');
            }
            if (! Schema::hasColumn('pesanan', 'refund_catatan_admin')) {
                $table->string('refund_catatan_admin', 500)->nullable()->after('refund_failure_reason');
            }
            if (! Schema::hasColumn('pesanan', 'refunded_at')) {
                $table->timestamp('refunded_at')->nullable()->after('refund_catatan_admin');
            }
        });
    }

    public function down(): void
    {
        Schema::table('pesanan', function (Blueprint $table): void {
            if (Schema::hasColumn('pesanan', 'kurir_user_id')) {
                $table->dropConstrainedForeignId('kurir_user_id');
            }
            $kolom = [
                'permintaan_batal_pada',
                'permintaan_batal_alasan',
                'permintaan_batal_rekening',
                'permintaan_batal_status',
                'permintaan_batal_catatan_admin',
                'refund_status',
                'refund_amount',
                'refund_method',
                'xendit_refund_id',
                'refund_rekening_tujuan',
                'refund_failure_reason',
                'refund_catatan_admin',
                'refunded_at',
            ];
            foreach ($kolom as $item) {
                if (Schema::hasColumn('pesanan', $item)) {
                    $table->dropColumn($item);
                }
            }
        });

        Schema::table('produk', function (Blueprint $table): void {
            foreach (['gambar_data', 'gambar_mime'] as $item) {
                if (Schema::hasColumn('produk', $item)) {
                    $table->dropColumn($item);
                }
            }
        });

        Schema::table('users', function (Blueprint $table): void {
            if (Schema::hasColumn('users', 'kurir_id')) {
                $table->dropConstrainedForeignId('kurir_id');
            }
            foreach (['role', 'phone', 'aktif'] as $item) {
                if (Schema::hasColumn('users', $item)) {
                    $table->dropColumn($item);
                }
            }
        });
    }
};
