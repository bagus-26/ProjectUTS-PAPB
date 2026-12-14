<?php

namespace App\Services;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Ongkos kirim RajaOngkir (Komerce) dari toko ke kecamatan tujuan.
 *
 * Hasil terendah dari layanan kurir yang dikonfigurasi dipakai agar pelanggan
 * tidak membayar layanan kargo yang jauh lebih mahal. Kegagalan API tidak
 * melempar exception; pemanggil memakai tarif kurir internal sebagai cadangan.
 */
class RajaOngkirService
{
    public function ongkosKirim(string $tujuan): ?int
    {
        $tujuan = trim((string) preg_replace('/\s+/', ' ', $tujuan));

        if (! $this->siap() || $tujuan === '') {
            return null;
        }

        $berat = (int) config('rajaongkir.berat_gram', 1000);
        $kunci = sprintf(
            'rajaongkir:%s:%s:%s:%d',
            md5(mb_strtolower($tujuan)),
            (string) config('rajaongkir.origin_id'),
            (string) config('rajaongkir.courier'),
            $berat,
        );

        return Cache::remember(
            $kunci,
            now()->addMinutes((int) config('rajaongkir.cache_minutes', 10)),
            fn (): ?int => $this->hitung($tujuan, $berat),
        );
    }

    public function siap(): bool
    {
        return trim((string) config('rajaongkir.api_key')) !== ''
            && trim((string) config('rajaongkir.origin_id')) !== '';
    }

    private function hitung(string $tujuan, int $berat): ?int
    {
        $dasar = rtrim((string) config('rajaongkir.base_url'), '/');
        $waktu = (int) config('rajaongkir.timeout', 4);
        $header = ['key' => trim((string) config('rajaongkir.api_key'))];

        try {
            $destinasi = Http::withHeaders($header)
                ->acceptJson()
                ->connectTimeout(min(3, $waktu))
                ->timeout($waktu)
                ->get($dasar.'/destination/domestic-destination', [
                    'search' => $tujuan,
                    'limit' => 1,
                ]);

            if (! $destinasi->successful()) {
                Log::warning('RajaOngkir menolak pencarian tujuan.', [
                    'status' => $destinasi->status(),
                    'tujuan' => $tujuan,
                ]);

                return null;
            }

            $tujuanId = $destinasi->json('data.0.id');

            if ($tujuanId === null) {
                return null;
            }

            $biaya = Http::withHeaders($header)
                ->acceptJson()
                ->asForm()
                ->connectTimeout(min(3, $waktu))
                ->timeout($waktu)
                ->post($dasar.'/calculate/domestic-cost', [
                    'origin' => (string) config('rajaongkir.origin_id'),
                    'destination' => (string) $tujuanId,
                    'weight' => $berat,
                    'courier' => (string) config('rajaongkir.courier'),
                ]);

            if (! $biaya->successful()) {
                Log::warning('RajaOngkir menolak perhitungan ongkos kirim.', [
                    'status' => $biaya->status(),
                    'tujuan' => $tujuan,
                ]);

                return null;
            }

            $layanan = collect($biaya->json('data'))
                ->filter(fn ($baris): bool => is_array($baris) && isset($baris['cost']))
                ->sortBy(fn (array $baris): int => (int) $baris['cost'])
                ->first();

            return $layanan === null ? null : (int) $layanan['cost'];
        } catch (Throwable $exception) {
            Log::warning('RajaOngkir tidak dapat dihubungi.', [
                'tujuan' => $tujuan,
                'pesan' => $exception->getMessage(),
            ]);

            return null;
        }
    }
}
