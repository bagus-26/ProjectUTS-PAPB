<?php

namespace App\Http\Controllers\Admin;

use App\Exceptions\ApiException;
use App\Http\Controllers\Controller;
use App\Models\Pesanan;
use App\Models\Produk;
use App\Support\JamOperasiToko;
use App\Support\StatusPesanan;
use App\Support\Uang;
use Illuminate\Http\Request;
use Illuminate\View\View;

class DashboardController extends Controller
{
    public function index(Request $request, JamOperasiToko $jamOperasiToko): View
    {
        $rentang = (int) $request->query('rentang', 7) === 30 ? 30 : 7;
        $statusToko = $this->statusToko($jamOperasiToko);
        $mulaiHariIni = today();

        $statistik = [
            'pesanan_hari_ini' => Pesanan::query()
                ->where('created_at', '>=', $mulaiHariIni)
                ->where('created_at', '<', $mulaiHariIni->copy()->addDay())
                ->count(),
            'perlu_konfirmasi' => Pesanan::query()
                ->where('status', StatusPesanan::MENUNGGU_KONFIRMASI)
                ->count(),
            'pendapatan' => (int) Pesanan::query()
                ->whereIn('status', [
                    StatusPesanan::DIBAYAR,
                    StatusPesanan::DIPROSES,
                    StatusPesanan::DIKIRIM,
                    StatusPesanan::SELESAI,
                ])
                ->sum('total'),
            'produk_aktif' => Produk::query()
                ->where('tersedia', true)
                ->where('stok', '>', 0)
                ->count(),
        ];

        $hitungStatus = Pesanan::query()
            ->selectRaw('status, count(*) as jumlah')
            ->groupBy('status')
            ->pluck('jumlah', 'status')
            ->all();

        $pesananTerbaru = Pesanan::query()
            ->with(['kurir', 'metodePembayaran'])
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->limit(8)
            ->get();

        $pesananAktif = Pesanan::query()
            ->whereIn('status', StatusPesanan::aktif())
            ->count();

        $mulaiGrafik = now()->startOfDay()->subDays($rentang - 1);

        $pendapatanHarian = Pesanan::query()
            ->whereIn('status', [
                StatusPesanan::DIBAYAR,
                StatusPesanan::DIPROSES,
                StatusPesanan::DIKIRIM,
                StatusPesanan::SELESAI,
            ])
            ->where('created_at', '>=', $mulaiGrafik)
            ->selectRaw('DATE(created_at) as tanggal, SUM(total) as total')
            ->groupBy('tanggal')
            ->pluck('total', 'tanggal');

        $grafikPendapatan = collect(range(0, $rentang - 1))->map(function (int $selisih) use ($mulaiGrafik, $pendapatanHarian): array {
            $tanggal = $mulaiGrafik->copy()->addDays($selisih);
            $total = (int) ($pendapatanHarian[$tanggal->toDateString()] ?? 0);

            $ringkas = match (true) {
                $total >= 1_000_000 => 'Rp '.number_format($total / 1_000_000, 1, ',', '.').'jt',
                $total >= 1_000 => 'Rp '.number_format($total / 1_000, 0, ',', '.').'rb',
                default => 'Rp '.number_format($total, 0, ',', '.'),
            };

            return [
                'label' => ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'][$tanggal->dayOfWeek],
                'tanggal' => $tanggal->format('d/m'),
                'total' => $total,
                'ringkas' => $ringkas,
                'rupiah' => Uang::rupiah($total),
            ];
        });

        $maksGrafik = max(1, (int) $grafikPendapatan->max('total'));

        $grafikPendapatan = $grafikPendapatan->map(fn (array $item): array => [
            ...$item,
            'persen' => $item['total'] > 0
                ? max(6, (int) round($item['total'] / $maksGrafik * 100))
                : 0,
        ]);

        $stokMenipis = Produk::query()
            ->where('tersedia', true)
            ->where('stok', '<=', 5)
            ->orderBy('stok')
            ->limit(5)
            ->get();

        return view('admin.dashboard', [
            'statistik' => $statistik,
            'pendapatan' => Uang::rupiah($statistik['pendapatan']),
            'hitungStatus' => $hitungStatus,
            'pesananTerbaru' => $pesananTerbaru,
            'pesananAktif' => $pesananAktif,
            'statusToko' => $statusToko,
            'grafikPendapatan' => $grafikPendapatan,
            'rentang' => $rentang,
            'stokMenipis' => $stokMenipis,
        ]);
    }

    /**
     * @return array{buka: bool, tutup_manual: bool, jam_buka: string, jam_tutup: string, pesan: string}
     */
    private function statusToko(JamOperasiToko $jamOperasiToko): array
    {
        try {
            return $jamOperasiToko->status();
        } catch (ApiException) {
            return [
                'buka' => false,
                'tutup_manual' => false,
                'jam_buka' => '08:00',
                'jam_tutup' => '21:00',
                'pesan' => 'Konfigurasi toko belum tersedia. Buka menu Jam Kerja untuk mengaturnya.',
            ];
        }
    }
}
