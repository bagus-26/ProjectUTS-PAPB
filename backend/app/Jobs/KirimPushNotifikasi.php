<?php

namespace App\Jobs;

use App\Services\FcmService;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;

class KirimPushNotifikasi implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    public int $backoff = 10;

    /**
     * @param  array<string, mixed>  $data
     */
    public function __construct(
        public readonly int $pelangganId,
        public readonly string $judul,
        public readonly string $pesan,
        public readonly array $data = [],
    ) {}

    public function handle(FcmService $fcm): void
    {
        $fcm->kirimKePelanggan($this->pelangganId, $this->judul, $this->pesan, $this->data);
    }
}
