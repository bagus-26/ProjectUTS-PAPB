<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Kurir;
use App\Models\MetodePembayaran;
use App\Models\Pelanggan;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\View\View;

class ReferensiController extends Controller
{
    public function index(): View
    {
        return view('admin.referensi.index', [
            'kurir' => Kurir::query()->orderBy('tarif')->orderBy('id')->get(),
            'metode' => MetodePembayaran::query()->orderBy('id')->get(),
            'pelanggan' => Pelanggan::query()
                ->withCount('pesanan')
                ->orderBy('id')
                ->get(),
            'tokoDefault' => [
                'nama' => config('toko.nama', 'MakanYuk! Sukun'),
                'latitude' => (float) config('toko.latitude', -7.9912),
                'longitude' => (float) config('toko.longitude', 112.6208),
            ],
        ]);
    }

    public function updateKurir(Request $request, Kurir $kurir): RedirectResponse
    {
        $data = $request->validate([
            'patokan_nama' => ['nullable', 'string', 'max:120'],
            'patokan_latitude' => ['required', 'numeric', 'between:-90,90'],
            'patokan_longitude' => ['required', 'numeric', 'between:-180,180'],
            'jarak_min_km' => ['nullable', 'numeric', 'min:0', 'max:500'],
            'jarak_maks_km' => ['nullable', 'numeric', 'min:0.5', 'max:500'],
            'tarif' => ['required', 'integer', 'min:0', 'max:500000'],
            'aktif' => ['nullable', 'boolean'],
        ]);

        $minKm = isset($data['jarak_min_km']) && $data['jarak_min_km'] !== '' ? (float) $data['jarak_min_km'] : 0.0;
        $maksKm = isset($data['jarak_maks_km']) && $data['jarak_maks_km'] !== '' ? (float) $data['jarak_maks_km'] : null;

        $kurir->update([
            'patokan_nama' => trim((string) ($data['patokan_nama'] ?? '')) ?: $kurir->patokan_nama,
            'patokan_latitude' => (float) $data['patokan_latitude'],
            'patokan_longitude' => (float) $data['patokan_longitude'],
            'jarak_min_km' => $minKm,
            'jarak_maks_km' => $maksKm,
            'tarif' => (int) $data['tarif'],
            'aktif' => $request->boolean('aktif'),
        ]);

        return redirect()->route('admin.referensi.index')->with(
            'sukses',
            "Patokan koordinat dan jarak {$kurir->nama} berhasil diperbarui.",
        );
    }
}
