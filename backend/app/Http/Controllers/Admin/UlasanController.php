<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Pesanan;
use App\Models\UlasanProduk;
use App\Support\StatusPesanan;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\View\View;

class UlasanController extends Controller
{
    public function index(Request $request): View
    {
        $tab = $request->query('tab', 'semua');
        if (! in_array($tab, ['semua', 'pembatalan', 'produk'], true)) {
            $tab = 'semua';
        }

        $cari = trim((string) $request->query('cari', ''));
        $aktor = trim((string) $request->query('aktor', ''));

        $pembatalanQuery = Pesanan::query()
            ->with(['pelanggan', 'kurir'])
            ->where('status', StatusPesanan::DIBATALKAN)
            ->when($aktor !== '', fn ($q) => $q->where('dibatalkan_oleh', $aktor))
            ->when($cari !== '', function ($q) use ($cari): void {
                $q->where(function ($sub) use ($cari): void {
                    $sub->where('nomor_pesanan', 'like', '%'.$cari.'%')
                        ->orWhere('nama_penerima', 'like', '%'.$cari.'%')
                        ->orWhere('alasan_pembatalan', 'like', '%'.$cari.'%');
                });
            })
            ->orderByDesc('dibatalkan_pada')
            ->orderByDesc('updated_at');

        $daftarPembatalan = $pembatalanQuery->paginate(10, ['*'], 'hal_batal')->withQueryString();

        $daftarPermintaanBatal = Pesanan::query()
            ->with(['pelanggan', 'kurir'])
            ->where('permintaan_batal_status', 'menunggu')
            ->where('status', '!=', StatusPesanan::DIBATALKAN)
            ->orderBy('permintaan_batal_pada')
            ->orderBy('id')
            ->get();

        $ulasanQuery = UlasanProduk::query()
            ->with(['pelanggan', 'produk', 'pesanan'])
            ->when($cari !== '', function ($q) use ($cari): void {
                $q->where(function ($sub) use ($cari): void {
                    $sub->where('komentar', 'like', '%'.$cari.'%')
                        ->orWhereHas('produk', fn ($p) => $p->where('nama', 'like', '%'.$cari.'%'))
                        ->orWhereHas('pelanggan', fn ($c) => $c->where('nama', 'like', '%'.$cari.'%'));
                });
            })
            ->orderByDesc('created_at')
            ->orderByDesc('id');

        $daftarUlasan = $ulasanQuery->paginate(12, ['*'], 'hal_ulasan')->withQueryString();

        return view('admin.ulasan.index', [
            'tab' => $tab,
            'cari' => $cari,
            'aktor' => $aktor,
            'daftarPembatalan' => $daftarPembatalan,
            'daftarPermintaanBatal' => $daftarPermintaanBatal,
            'daftarUlasan' => $daftarUlasan,
            'statistik' => [
                'total_batal' => Pesanan::query()->where('status', StatusPesanan::DIBATALKAN)->count(),
                'batal_pelanggan' => Pesanan::query()->where('status', StatusPesanan::DIBATALKAN)->where('dibatalkan_oleh', 'pelanggan')->count(),
                'batal_admin' => Pesanan::query()->where('status', StatusPesanan::DIBATALKAN)->where('dibatalkan_oleh', 'admin')->count(),
                'total_ulasan' => UlasanProduk::query()->count(),
                'ulasan_foto' => UlasanProduk::query()
                    ->where(function ($q): void {
                        $q->where(fn ($s) => $s->whereNotNull('foto')->where('foto', '!=', ''))
                            ->orWhere(fn ($s) => $s->whereNotNull('video')->where('video', '!=', ''));
                    })
                    ->count(),
            ],
        ]);
    }

    public function simpanCatatanPembatalan(Request $request, Pesanan $pesanan): RedirectResponse
    {
        if ($pesanan->status !== StatusPesanan::DIBATALKAN) {
            return redirect()->back()->with('galat', 'Catatan pembatalan hanya dapat diisi untuk pesanan yang dibatalkan.');
        }

        $data = $request->validate([
            'alasan_pembatalan' => ['nullable', 'string', 'max:500'],
            'catatan_admin_pembatalan' => ['nullable', 'string', 'max:500'],
        ]);

        $perubahan = [];
        if (array_key_exists('alasan_pembatalan', $data)) {
            $alasan = trim((string) ($data['alasan_pembatalan'] ?? ''));
            if ($alasan !== '') {
                $perubahan['alasan_pembatalan'] = $alasan;
            }
        }
        if (array_key_exists('catatan_admin_pembatalan', $data)) {
            $catatan = trim((string) ($data['catatan_admin_pembatalan'] ?? ''));
            $perubahan['catatan_admin_pembatalan'] = $catatan !== '' ? $catatan : null;
        }

        if ($perubahan !== []) {
            $pesanan->update($perubahan);
        }

        return redirect()->back()->with(
            'sukses',
            "Ulasan pembatalan pesanan {$pesanan->nomor_pesanan} berhasil disimpan.",
        );
    }
}
