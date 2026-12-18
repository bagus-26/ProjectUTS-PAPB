<?php

namespace App\Http\Controllers\Admin;

use App\Exceptions\ApiException;
use App\Http\Controllers\Controller;
use App\Models\Pesanan;
use App\Services\OngkirJarakService;
use App\Services\PembayaranService;
use App\Services\PesananService;
use App\Support\StatusPesanan;
use App\Support\Uang;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Illuminate\View\View;
use Symfony\Component\HttpFoundation\StreamedResponse;

class PesananController extends Controller
{
    public function index(Request $request): View
    {
        $filter = $this->bacaFilter($request);

        $daftar = $this->queryFilter($filter)
            ->paginate(15)
            ->withQueryString();

        $hitungStatus = Pesanan::query()
            ->selectRaw('status, count(*) as jumlah')
            ->groupBy('status')
            ->pluck('jumlah', 'status')
            ->all();

        return view('admin.pesanan.index', [
            'daftar' => $daftar,
            'status' => $filter['status'],
            'cari' => $filter['cari'],
            'dari' => $filter['dari'],
            'sampai' => $filter['sampai'],
            'hitungStatus' => $hitungStatus,
            'totalSemua' => Pesanan::query()->count(),
        ]);
    }

    public function eksporCsv(Request $request): StreamedResponse
    {
        $filter = $this->bacaFilter($request);
        $pesanan = $this->queryFilter($filter)->get();
        $namaBerkas = 'laporan-pesanan-'.now()->format('Ymd-His').'.csv';

        return response()->streamDownload(function () use ($pesanan): void {
            $out = fopen('php://output', 'w');
            if ($out === false) {
                return;
            }

            // BOM UTF-8 agar Excel membaca karakter dan format Rupiah dengan benar.
            fwrite($out, "\xEF\xBB\xBF");
            fputcsv($out, [
                'Nomor Pesanan',
                'Tanggal',
                'Penerima',
                'Telepon',
                'Alamat',
                'Kurir',
                'Metode Pembayaran',
                'Subtotal',
                'Ongkos Kirim',
                'Diskon',
                'Total',
                'Status',
            ]);

            foreach ($pesanan as $item) {
                fputcsv($out, [
                    $item->nomor_pesanan,
                    $item->created_at?->format('Y-m-d H:i:s') ?? '',
                    $item->nama_penerima,
                    $item->phone ?? '',
                    $item->alamat_penerima,
                    $item->kurir?->nama ?? '',
                    $item->metodePembayaran?->nama ?? '',
                    $item->subtotal,
                    $item->ongkos_kirim,
                    $item->discount_amount,
                    $item->total,
                    StatusPesanan::label($item->status),
                ]);
            }

            fclose($out);
        }, $namaBerkas, [
            'Content-Type' => 'text/csv; charset=UTF-8',
        ]);
    }

    public function eksporLaporan(Request $request): View
    {
        $filter = $this->bacaFilter($request);
        $pesanan = $this->queryFilter($filter)->get();
        $totalPendapatan = (int) $pesanan
            ->whereIn('status', [
                StatusPesanan::DIBAYAR,
                StatusPesanan::DIPROSES,
                StatusPesanan::DIKIRIM,
                StatusPesanan::SELESAI,
            ])
            ->sum('total');

        return view('admin.pesanan.laporan', [
            'pesanan' => $pesanan,
            'filter' => $filter,
            'totalPendapatan' => Uang::rupiah($totalPendapatan),
            'dibuatPada' => now()->format('d/m/Y H:i').' WIB',
        ]);
    }

    public function show(Pesanan $pesanan, OngkirJarakService $ongkirJarak): View
    {
        $pesanan->load(['pelanggan', 'kurir', 'metodePembayaran', 'detail', 'voucher.promo', 'riwayatStatus', 'ulasan']);

        $transisi = StatusPesanan::transisi($pesanan->status);
        // FR-PAY-04: pesanan Xendit wajib dibayar melalui webhook terverifikasi,
        // admin tidak bisa menandai dibayar secara manual di panel.
        if (PembayaranService::memakaiXendit($pesanan) && $pesanan->status === StatusPesanan::MENUNGGU_PEMBAYARAN) {
            $transisi = array_values(array_filter(
                $transisi,
                fn (string $tujuan): bool => $tujuan === StatusPesanan::DIBATALKAN,
            ));
        }

        $patokan = $ongkirJarak->koordinatPatokan($pesanan->kurir);
        $jarakTokoKeTujuan = $ongkirJarak->jarakAntarTitikKm(
            $patokan['latitude'],
            $patokan['longitude'],
            $pesanan->latitude,
            $pesanan->longitude,
        );
        $jarakKurirKeTujuan = $ongkirJarak->jarakAntarTitikKm(
            $pesanan->kurir_latitude,
            $pesanan->kurir_longitude,
            $pesanan->latitude,
            $pesanan->longitude,
        );

        return view('admin.pesanan.show', [
            'pesanan' => $pesanan,
            'transisi' => $transisi,
            'patokan' => $patokan,
            'jarakTokoKeTujuan' => $jarakTokoKeTujuan,
            'jarakKurirKeTujuan' => $jarakKurirKeTujuan,
        ]);
    }

    public function ubahStatus(Request $request, Pesanan $pesanan, PesananService $pesananService): RedirectResponse
    {
        $data = $request->validate([
            'status' => ['required', 'string', Rule::in(StatusPesanan::semua())],
            'alasan_pembatalan' => ['nullable', 'string', 'max:500'],
        ]);

        if (
            PembayaranService::memakaiXendit($pesanan)
            && $pesanan->status === StatusPesanan::MENUNGGU_PEMBAYARAN
            && in_array($data['status'], [StatusPesanan::DIBAYAR, StatusPesanan::MENUNGGU_KONFIRMASI], true)
        ) {
            return redirect()->back()->with(
                'galat',
                'Pembayaran Xendit hanya dapat dikonfirmasi otomatis melalui webhook terverifikasi.',
            );
        }

        try {
            $pesananService->ubahStatus(
                $pesanan->id,
                $data['status'],
                null,
                'admin',
                null,
                $data['alasan_pembatalan'] ?? null,
            );
        } catch (ApiException $exception) {
            if (
                is_array($exception->data)
                && ($exception->data['status_sekarang'] ?? null) === $data['status']
            ) {
                return redirect()->back()->with(
                    'sukses',
                    sprintf(
                        'Status pesanan %s sudah berstatus %s.',
                        $pesanan->nomor_pesanan,
                        StatusPesanan::label($data['status']),
                    ),
                );
            }

            return redirect()->back()->with('galat', $exception->getMessage());
        }

        return redirect()->back()->with(
            'sukses',
            sprintf(
                'Status pesanan %s berhasil diubah menjadi %s.',
                $pesanan->nomor_pesanan,
                StatusPesanan::label($data['status']),
            ),
        );
    }

    public function perbaruiTracking(Request $request, Pesanan $pesanan, OngkirJarakService $ongkirJarak): RedirectResponse
    {
        $data = $request->validate([
            'kurir_nama_petugas' => ['nullable', 'string', 'max:80'],
            'kurir_telepon' => ['nullable', 'string', 'max:30'],
            'estimasi_tiba_menit' => ['nullable', 'integer', 'min:1', 'max:360'],
            'kurir_latitude' => ['nullable', 'numeric', 'between:-90,90'],
            'kurir_longitude' => ['nullable', 'numeric', 'between:-180,180'],
        ]);

        if (
            empty($data['estimasi_tiba_menit'])
            && isset($data['kurir_latitude'], $data['kurir_longitude'])
            && $pesanan->latitude !== null
            && $pesanan->longitude !== null
        ) {
            $jarakSisa = $ongkirJarak->jarakAntarTitikKm(
                (float) $data['kurir_latitude'],
                (float) $data['kurir_longitude'],
                $pesanan->latitude,
                $pesanan->longitude,
            );
            if ($jarakSisa !== null) {
                $data['estimasi_tiba_menit'] = max(3, (int) round($jarakSisa * 3.5 + 3));
            }
        }

        $pesanan->update($data);

        return redirect()->back()->with(
            'sukses',
            "Info pelacakan kurir untuk pesanan {$pesanan->nomor_pesanan} berhasil diperbarui.",
        );
    }

    /**
     * @return array{status: string, cari: string, dari: string, sampai: string}
     */
    private function bacaFilter(Request $request): array
    {
        $status = (string) $request->query('status', '');
        if (! in_array($status, StatusPesanan::semua(), true)) {
            $status = '';
        }

        return [
            'status' => $status,
            'cari' => trim((string) $request->query('cari', '')),
            'dari' => trim((string) $request->query('dari', '')),
            'sampai' => trim((string) $request->query('sampai', '')),
        ];
    }

    /**
     * @param  array{status: string, cari: string, dari: string, sampai: string}  $filter
     * @return Builder<Pesanan>
     */
    private function queryFilter(array $filter): Builder
    {
        return Pesanan::query()
            ->with(['kurir', 'metodePembayaran'])
            ->when($filter['status'] !== '', fn ($query) => $query->where('status', $filter['status']))
            ->when($filter['cari'] !== '', function ($query) use ($filter): void {
                $cari = $filter['cari'];
                $query->where(function ($inner) use ($cari): void {
                    $inner->where('nomor_pesanan', 'like', '%'.$cari.'%')
                        ->orWhere('nama_penerima', 'like', '%'.$cari.'%');
                });
            })
            ->when($filter['dari'] !== '', fn ($query) => $query->whereDate('created_at', '>=', $filter['dari']))
            ->when($filter['sampai'] !== '', fn ($query) => $query->whereDate('created_at', '<=', $filter['sampai']))
            ->orderByDesc('created_at')
            ->orderByDesc('id');
    }
}
