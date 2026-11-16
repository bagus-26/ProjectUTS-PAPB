<?php

namespace Database\Seeders;

use App\Models\MetodePembayaran;
use Illuminate\Database\Seeder;

class MetodePembayaranSeeder extends Seeder
{
    /**
     * Run the database seeds.
     */
    public function run(): void
    {
        $metode = [
            ['kode' => 'xendit_qris', 'nama' => 'QRIS (GoPay, OVO, DANA, ShopeePay)'],
            ['kode' => 'xendit_ewallet', 'nama' => 'E-Wallet (OVO, DANA, ShopeePay, LinkAja)'],
            ['kode' => 'xendit_va', 'nama' => 'Virtual Account Bank'],
            ['kode' => 'xendit_kartu', 'nama' => 'Kartu Kredit / Debit'],
            ['kode' => 'xendit_gopay', 'nama' => 'GoPay'],
            ['kode' => 'xendit_dana', 'nama' => 'DANA'],
            ['kode' => 'xendit_ovo', 'nama' => 'OVO'],
            ['kode' => 'xendit_transfer', 'nama' => 'Transfer Bank'],
        ];

        foreach ($metode as $data) {
            MetodePembayaran::query()->updateOrCreate(
                ['kode' => $data['kode']],
                ['nama' => $data['nama'], 'aktif' => true],
            );
        }
    }
}
