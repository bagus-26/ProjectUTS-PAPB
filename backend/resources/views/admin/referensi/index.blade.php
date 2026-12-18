@extends('admin.layouts.app')

@section('judul', 'Kurir & Pembayaran')

@section('konten')
    <div class="page-head">
        <div>
            <h1>Data Referensi</h1>
            <p>Atur patokan koordinat, rentang jarak antar kurir, tarif, metode pembayaran, dan daftar pelanggan.</p>
        </div>
    </div>

    <div class="stack">
        <section class="card">
            <div class="card-header">
                <div>
                    <h2 class="card-title">Kurir Toko &amp; Patokan Jarak / Koordinat</h2>
                    <p class="card-sub">
                        Patokan default toko: <strong>{{ $tokoDefault['nama'] }}</strong>
                        (<code>{{ $tokoDefault['latitude'] }}, {{ $tokoDefault['longitude'] }}</code>).
                        Pengaturan ini dipakai langsung oleh <code>GET /api/kurir</code> dan perhitungan ongkir checkout.
                    </p>
                </div>
            </div>

            <div class="stack" style="gap: 14px;">
                @foreach ($kurir as $item)
                    <form method="POST" action="{{ route('admin.referensi.kurir.update', $item) }}"
                          style="padding: 14px; border: 1px solid rgba(0,0,0,0.1); border-radius: 12px;">
                        @csrf
                        @method('PATCH')
                        <div style="display: flex; justify-content: space-between; align-items: center; flex-wrap: wrap; gap: 8px; margin-bottom: 10px;">
                            <div>
                                <div class="cell-main">{{ $item->nama }}</div>
                                <div class="cell-sub">{{ $item->wilayah }}</div>
                            </div>
                            <span class="badge badge-{{ $item->aktif ? 'success' : 'neutral' }}">
                                {{ $item->aktif ? 'Aktif' : 'Nonaktif' }}
                            </span>
                        </div>
                        <div class="form-grid" style="grid-template-columns: repeat(auto-fit, minmax(160px, 1fr)); gap: 10px;">
                            <div class="field">
                                <label>Nama Patokan</label>
                                <input type="text" name="patokan_nama" value="{{ $item->patokan_nama ?? $tokoDefault['nama'] }}" maxlength="120">
                            </div>
                            <div class="field">
                                <label>Latitude Patokan</label>
                                <input type="number" step="0.000001" name="patokan_latitude" value="{{ $item->patokan_latitude ?? $tokoDefault['latitude'] }}" required>
                            </div>
                            <div class="field">
                                <label>Longitude Patokan</label>
                                <input type="number" step="0.000001" name="patokan_longitude" value="{{ $item->patokan_longitude ?? $tokoDefault['longitude'] }}" required>
                            </div>
                            <div class="field">
                                <label>Jarak Min (km)</label>
                                <input type="number" step="0.5" min="0" name="jarak_min_km" value="{{ $item->jarak_min_km ?? 0 }}">
                            </div>
                            <div class="field">
                                <label>Jarak Maks (km, kosong = bebas)</label>
                                <input type="number" step="0.5" min="0.5" name="jarak_maks_km" value="{{ $item->jarak_maks_km }}">
                            </div>
                            <div class="field">
                                <label>Tarif Dasar (Rp)</label>
                                <input type="number" min="0" name="tarif" value="{{ $item->tarif }}" required>
                            </div>
                        </div>
                        <div style="display: flex; justify-content: space-between; align-items: center; margin-top: 10px;">
                            <label style="display: flex; align-items: center; gap: 6px; font-size: 13px;">
                                <input type="checkbox" name="aktif" value="1" @checked($item->aktif)>
                                Aktifkan kurir ini
                            </label>
                            <button class="btn btn-sm btn-primary" type="submit">Simpan Patokan Kurir</button>
                        </div>
                    </form>
                @endforeach
            </div>
        </section>

        <section class="card">
            <div class="card-header">
                <div>
                    <h2 class="card-title">Metode Pembayaran</h2>
                    <p class="card-sub">Metode simulasi yang tersedia pada layar checkout Flutter.</p>
                </div>
            </div>

            <div class="table-wrap">
                <table>
                    <thead>
                        <tr>
                            <th>Kode</th>
                            <th>Nama</th>
                            <th>Status</th>
                        </tr>
                    </thead>
                    <tbody>
                        @foreach ($metode as $item)
                            <tr>
                                <td><code>{{ $item->kode }}</code></td>
                                <td class="cell-main">{{ $item->nama }}</td>
                                <td>
                                    <span class="badge badge-{{ $item->aktif ? 'success' : 'neutral' }}">
                                        {{ $item->aktif ? 'Aktif' : 'Nonaktif' }}
                                    </span>
                                </td>
                            </tr>
                        @endforeach
                    </tbody>
                </table>
            </div>
        </section>

        <section class="card">
            <div class="card-header">
                <div>
                    <h2 class="card-title">Pelanggan</h2>
                    <p class="card-sub">Akun pelanggan yang terdaftar pada API aplikasi mobile.</p>
                </div>
            </div>

            <div class="table-wrap">
                <table>
                    <thead>
                        <tr>
                            <th>ID</th>
                            <th>Nama</th>
                            <th>Jumlah Pesanan</th>
                            <th>Dibuat</th>
                        </tr>
                    </thead>
                    <tbody>
                        @foreach ($pelanggan as $item)
                            <tr>
                                <td>#{{ $item->id }}</td>
                                <td class="cell-main">{{ $item->nama }}</td>
                                <td>{{ $item->pesanan_count }}</td>
                                <td class="cell-sub">{{ $item->created_at?->format('d/m/Y H:i') }}</td>
                            </tr>
                        @endforeach
                    </tbody>
                </table>
            </div>
        </section>
    </div>
@endsection
