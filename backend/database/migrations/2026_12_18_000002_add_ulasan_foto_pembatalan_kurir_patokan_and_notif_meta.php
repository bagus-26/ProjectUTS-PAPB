<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('ulasan_produk', function (Blueprint $table) {
            $table->mediumText('foto')->nullable()->after('komentar');
            $table->string('foto_mime', 40)->nullable()->after('foto');
        });

        Schema::table('pesanan', function (Blueprint $table) {
            $table->string('alasan_pembatalan', 500)->nullable()->after('status');
            $table->string('catatan_admin_pembatalan', 500)->nullable()->after('alasan_pembatalan');
            $table->string('dibatalkan_oleh', 30)->nullable()->after('catatan_admin_pembatalan');
            $table->timestamp('dibatalkan_pada')->nullable()->after('selesai_at');
        });

        Schema::table('kurir', function (Blueprint $table) {
            $table->string('patokan_nama', 120)->nullable()->after('wilayah');
            $table->decimal('patokan_latitude', 10, 7)->nullable()->after('patokan_nama');
            $table->decimal('patokan_longitude', 10, 7)->nullable()->after('patokan_latitude');
            $table->decimal('jarak_min_km', 6, 2)->nullable()->after('patokan_longitude');
            $table->decimal('jarak_maks_km', 6, 2)->nullable()->after('jarak_min_km');
        });

        $kurirRows = DB::table('kurir')->select('id', 'nama', 'wilayah')->get();
        foreach ($kurirRows as $row) {
            $teks = strtolower($row->nama.' '.$row->wilayah);
            if (str_contains($teks, 'kampus') || str_contains($teks, 'soepraoen')) {
                DB::table('kurir')->where('id', $row->id)->update([
                    'patokan_nama' => 'Kampus ITSK RS dr. Soepraoen (Sukun)',
                    'patokan_latitude' => -7.9912,
                    'patokan_longitude' => 112.6208,
                    'jarak_min_km' => 0,
                    'jarak_maks_km' => 5.0,
                ]);
            } elseif (str_contains($teks, 'dalam kota') || (str_contains($teks, 'kota malang') && ! str_contains($teks, 'kabupaten'))) {
                DB::table('kurir')->where('id', $row->id)->update([
                    'patokan_nama' => 'Pos Kurir Kota Malang (Sukun)',
                    'patokan_latitude' => -7.9912,
                    'patokan_longitude' => 112.6208,
                    'jarak_min_km' => 0,
                    'jarak_maks_km' => 15.0,
                ]);
            } else {
                DB::table('kurir')->where('id', $row->id)->update([
                    'patokan_nama' => 'Hub Pengiriman Malang Raya (Sukun)',
                    'patokan_latitude' => -7.9912,
                    'patokan_longitude' => 112.6208,
                    'jarak_min_km' => 0,
                    'jarak_maks_km' => null,
                ]);
            }
        }

        Schema::table('notifikasi', function (Blueprint $table) {
            // Tanpa FK karena NotifikasiPesananTest menguji instance pesanan non-persisted (id = 99).
            $table->unsignedBigInteger('pesanan_id')->nullable()->index()->after('tipe');
            $table->json('data')->nullable()->after('pesanan_id');
        });

        Schema::create('pengaturan_sistem', function (Blueprint $table) {
            $table->id();
            $table->string('kunci', 100)->unique();
            $table->longText('nilai')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('pengaturan_sistem');

        Schema::table('notifikasi', function (Blueprint $table) {
            $table->dropIndex(['pesanan_id']);
            $table->dropColumn(['pesanan_id', 'data']);
        });

        Schema::table('kurir', function (Blueprint $table) {
            $table->dropColumn([
                'patokan_nama',
                'patokan_latitude',
                'patokan_longitude',
                'jarak_min_km',
                'jarak_maks_km',
            ]);
        });

        Schema::table('pesanan', function (Blueprint $table) {
            $table->dropColumn([
                'alasan_pembatalan',
                'catatan_admin_pembatalan',
                'dibatalkan_oleh',
                'dibatalkan_pada',
            ]);
        });

        Schema::table('ulasan_produk', function (Blueprint $table) {
            $table->dropColumn(['foto', 'foto_mime']);
        });
    }
};
