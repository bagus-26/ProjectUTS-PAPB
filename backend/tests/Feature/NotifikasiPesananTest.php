<?php

namespace Tests\Feature;

use App\Jobs\KirimPushNotifikasi;
use App\Models\Pelanggan;
use App\Models\Pesanan;
use App\Services\NotifikasiService;
use App\Support\StatusPesanan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Queue;
use Tests\TestCase;

class NotifikasiPesananTest extends TestCase
{
    use RefreshDatabase;

    public function test_perubahan_status_membuat_notifikasi_dan_pekerjaan_push(): void
    {
        Queue::fake();

        $pelanggan = Pelanggan::query()->create([
            'nama' => 'Siti Aminah',
            'email' => 'siti@example.com',
            'token' => hash('sha256', 'token-uji'),
        ]);

        $pesanan = new Pesanan([
            'nomor_pesanan' => 'MY-TEST-001',
            'pelanggan_id' => $pelanggan->id,
            'status' => StatusPesanan::DIPROSES,
        ]);
        $pesanan->id = 99;

        app(NotifikasiService::class)->statusPesanan($pesanan);

        $this->assertDatabaseHas('notifikasi', [
            'user_id' => $pelanggan->id,
            'judul' => 'Pesanan sedang diproses',
            'tipe' => 'pesanan',
        ]);

        Queue::assertPushed(KirimPushNotifikasi::class, function (KirimPushNotifikasi $job) use ($pelanggan): bool {
            return $job->pelangganId === $pelanggan->id
                && $job->data['pesanan_id'] === '99'
                && $job->data['tipe'] === 'pesanan';
        });
    }
}
