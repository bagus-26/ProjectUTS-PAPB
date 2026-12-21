<?php

namespace App\Support;

use App\Exceptions\ApiException;
use App\Models\Toko;
use Carbon\CarbonInterface;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Throwable;

class JamOperasiToko
{
    public const KUNCI_CACHE = 'makanyuk:toko:profil';

    public static function lupakanCache(): void
    {
        try {
            Cache::forget(self::KUNCI_CACHE);
        } catch (Throwable) {
            // Tidak fatal jika cache sementara tidak tersedia.
        }
    }

    public function toko(): Toko
    {
        $data = Cache::remember(
            self::KUNCI_CACHE,
            now()->addSeconds(60),
            static fn (): ?array => Toko::query()->first()?->getAttributes(),
        );

        // Laravel menolak unserialisasi objek dari cache (`serializable_classes`
        // false); simpan atribut mentah lalu bentuk ulang model di sini.
        if (! is_array($data) || $data === []) {
            self::lupakanCache();
            $toko = Toko::query()->first();

            if ($toko === null) {
                throw new ApiException('Konfigurasi toko belum tersedia.', 500);
            }

            Cache::put(self::KUNCI_CACHE, $toko->getAttributes(), now()->addSeconds(60));

            return $toko;
        }

        $toko = new Toko;
        $toko->setRawAttributes($data, true);
        $toko->exists = true;

        return $toko;
    }

    public function apakahBuka(?CarbonInterface $waktu = null): bool
    {
        return $this->status($waktu)['buka'];
    }

    /**
     * @return array{buka: bool, tutup_manual: bool, jam_buka: string, jam_tutup: string, pesan: string}
     */
    public function status(?CarbonInterface $waktu = null): array
    {
        $toko = $this->toko();
        $sekarang = $waktu ?? Carbon::now();
        $jamBuka = $this->normalisasiJam($toko->jam_buka);
        $jamTutup = $this->normalisasiJam($toko->jam_tutup);
        $jamSekarang = $sekarang->format('H:i:s');
        $tutupManual = (bool) $toko->tutup_manual;

        // Mendukung jam tutup yang melewati tengah malam, mis. 18:00–02:00.
        $sesuaiJadwal = $jamTutup >= $jamBuka
            ? ($jamSekarang >= $jamBuka && $jamSekarang < $jamTutup)
            : ($jamSekarang >= $jamBuka || $jamSekarang < $jamTutup);

        $buka = ! $tutupManual && $sesuaiJadwal;

        return [
            'buka' => $buka,
            'tutup_manual' => $tutupManual,
            'jam_buka' => substr($jamBuka, 0, 5),
            'jam_tutup' => substr($jamTutup, 0, 5),
            'pesan' => $tutupManual
                ? 'Toko sedang ditutup sementara oleh admin. Silakan coba beberapa saat lagi.'
                : sprintf(
                    'Toko sedang tutup. Pesanan hanya dapat dibuat pukul %s–%s WIB.',
                    $this->formatJam($jamBuka),
                    $this->formatJam($jamTutup),
                ),
        ];
    }

    private function normalisasiJam(string $jam): string
    {
        return strlen($jam) === 5 ? $jam.':00' : $jam;
    }

    private function formatJam(string $jam): string
    {
        return str_replace(':', '.', substr($jam, 0, 5));
    }
}
