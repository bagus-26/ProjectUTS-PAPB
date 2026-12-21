@extends('kurir.layouts.app')

@section('judul', 'Detail Pengantaran')

@section('konten')
    <div class="page-head">
        <div>
            <div class="actions" style="margin-bottom: 6px;">
                <a class="btn btn-sm btn-outline" href="{{ route('kurir.dashboard') }}">← Kembali ke Pengantaran</a>
            </div>
            <h1>{{ $pesanan->nomor_pesanan }}</h1>
            <p>
                Dibuat {{ $pesanan->created_at?->format('d/m/Y H:i') }} WIB ·
                @include('admin.partials.status-badge', ['status' => $pesanan->status])
            </p>
        </div>
    </div>

    <div class="grid detail-grid">
        <div class="stack">
            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Aksi Pengantaran</h2>
                        <p class="card-sub">Perbarui status pengantaran sesuai kondisi di lapangan.</p>
                    </div>
                </div>

                @if ($bisaMulaiAntar)
                    <form method="POST" action="{{ route('kurir.pesanan.status', $pesanan) }}" data-konfirmasi="Mulai antar pesanan ini sekarang?">
                        @csrf
                        @method('PATCH')
                        <input type="hidden" name="status" value="{{ \App\Support\StatusPesanan::DIKIRIM }}">
                        <div class="field">
                            <label for="catatan_status">Catatan Pengantaran (opsional)</label>
                            <input id="catatan_status" type="text" name="catatan" maxlength="300" placeholder="Contoh: Pesanan sudah saya ambil dari toko">
                        </div>
                        <button class="btn btn-primary btn-block" type="submit">Mulai Antar Pesanan</button>
                    </form>
                @elseif ($bisaSelesaikan)
                    <form method="POST" action="{{ route('kurir.pesanan.status', $pesanan) }}" data-konfirmasi="Tandai pesanan ini sudah diterima pelanggan?">
                        @csrf
                        @method('PATCH')
                        <input type="hidden" name="status" value="{{ \App\Support\StatusPesanan::SELESAI }}">
                        <div class="field">
                            <label for="catatan_selesai">Catatan Penyelesaian (opsional)</label>
                            <input id="catatan_selesai" type="text" name="catatan" maxlength="300" placeholder="Contoh: Diterima langsung oleh pelanggan">
                        </div>
                        <button class="btn btn-success btn-block" type="submit">Selesaikan Pengantaran</button>
                    </form>
                @else
                    <div class="alert alert-info mb-0">
                        Pesanan berstatus <strong>{{ \App\Support\StatusPesanan::label($pesanan->status) }}</strong>. Tidak ada aksi pengantaran lanjutan.
                    </div>
                @endif
            </section>

            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Rincian Menu</h2>
                        <p class="card-sub">{{ $pesanan->detail->count() }} menu yang harus dibawa.</p>
                    </div>
                </div>

                <div class="table-wrap">
                    <table>
                        <thead>
                            <tr>
                                <th>Menu</th>
                                <th>Jumlah</th>
                                <th class="text-right">Subtotal</th>
                            </tr>
                        </thead>
                        <tbody>
                            @foreach ($pesanan->detail as $item)
                                <tr>
                                    <td>
                                        <div class="cell-main">{{ $item->nama_produk }}</div>
                                        @if ($item->varian_nama || $item->tingkat_pedas)
                                            <div class="cell-sub">
                                                {{ collect([$item->varian_nama, $item->tingkat_pedas ? str_replace('_', ' ', $item->tingkat_pedas) : null])->filter()->implode(' · ') }}
                                            </div>
                                        @endif
                                        @if ($item->catatan)
                                            <div class="item-note">Catatan: {{ $item->catatan }}</div>
                                        @endif
                                    </td>
                                    <td>{{ $item->jumlah }}x</td>
                                    <td class="text-right nowrap">{{ \App\Support\Uang::rupiah($item->subtotal) }}</td>
                                </tr>
                            @endforeach
                        </tbody>
                    </table>
                </div>

                <div class="divider"></div>

                <div class="total-box">
                    <div class="total-row">
                        <span class="muted">Subtotal</span>
                        <span>{{ \App\Support\Uang::rupiah($pesanan->subtotal) }}</span>
                    </div>
                    @if ($pesanan->discount_amount > 0)
                        <div class="total-row">
                            <span class="muted">Diskon voucher</span>
                            <span style="color: var(--green);">−{{ \App\Support\Uang::rupiah($pesanan->discount_amount) }}</span>
                        </div>
                    @endif
                    <div class="total-row">
                        <span class="muted">Ongkos kirim</span>
                        <span>{{ \App\Support\Uang::rupiah($pesanan->ongkos_kirim) }}</span>
                    </div>
                    <div class="total-row big">
                        <span>Total</span>
                        <span>{{ \App\Support\Uang::rupiah($pesanan->total) }}</span>
                    </div>
                </div>
            </section>

            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Riwayat Status</h2>
                        <p class="card-sub">Jejak perubahan status pesanan.</p>
                    </div>
                </div>

                @if ($pesanan->riwayatStatus->isEmpty())
                    <p class="muted small mb-0">Belum ada riwayat perubahan status tercatat.</p>
                @else
                    <div class="table-wrap">
                        <table>
                            <thead>
                                <tr>
                                    <th>Waktu</th>
                                    <th>Status</th>
                                    <th>Aktor</th>
                                    <th>Catatan</th>
                                </tr>
                            </thead>
                            <tbody>
                                @foreach ($pesanan->riwayatStatus as $riwayat)
                                    <tr>
                                        <td class="nowrap cell-sub">{{ $riwayat->created_at?->format('d/m/Y H:i') }} WIB</td>
                                        <td>
                                            @include('admin.partials.status-badge', ['status' => $riwayat->status_baru])
                                        </td>
                                        <td><span class="badge badge-neutral">{{ $riwayat->aktor }}</span></td>
                                        <td class="cell-sub">{{ $riwayat->catatan ?: '-' }}</td>
                                    </tr>
                                @endforeach
                            </tbody>
                        </table>
                    </div>
                @endif
            </section>
        </div>

        <div class="stack">
            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Tujuan Pengantaran</h2>
                    </div>
                </div>
                <div class="info-list">
                    <div class="info-row"><span>Penerima</span><strong>{{ $pesanan->nama_penerima }}</strong></div>
                    <div class="info-row">
                        <span>WhatsApp</span>
                        <strong>
                            @if ($pesanan->phone)
                                <a href="https://wa.me/{{ preg_replace('/^0/', '62', preg_replace('/\D+/', '', $pesanan->phone)) }}" target="_blank" rel="noopener">{{ $pesanan->phone }}</a>
                            @else
                                -
                            @endif
                        </strong>
                    </div>
                    <div class="info-row"><span>Label alamat</span><strong>[{{ $pesanan->label ?: 'Alamat' }}]</strong></div>
                    <div class="info-row">
                        <span>Alamat</span>
                        <strong>
                            {{ $pesanan->street_address ?: $pesanan->alamat_penerima }}
                            @if ($pesanan->region)
                                <br>{{ $pesanan->region }}
                            @endif
                            @if ($pesanan->detail_note)
                                <br><span class="cell-sub">Patokan: {{ $pesanan->detail_note }}</span>
                            @endif
                        </strong>
                    </div>
                    @if ($pesanan->latitude !== null && $pesanan->longitude !== null)
                        <div class="info-row">
                            <span>Navigasi</span>
                            <strong>
                                <a href="https://www.google.com/maps?q={{ $pesanan->latitude }},{{ $pesanan->longitude }}"
                                   target="_blank" rel="noopener">Buka di Google Maps</a>
                            </strong>
                        </div>
                    @endif
                    @if ($pesanan->estimasi_tiba_menit)
                        <div class="info-row"><span>Estimasi tiba</span><strong>{{ $pesanan->estimasi_tiba_menit }} menit</strong></div>
                    @endif
                </div>
            </section>

            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Pembayaran</h2>
                    </div>
                </div>
                <div class="info-list">
                    <div class="info-row"><span>Metode</span><strong>{{ $pesanan->metodePembayaran?->nama ?? '-' }}</strong></div>
                    <div class="info-row"><span>Total dibayar</span><strong>{{ \App\Support\Uang::rupiah($pesanan->total) }}</strong></div>
                    <div class="info-row"><span>Ongkos kirim</span><strong>{{ \App\Support\Uang::rupiah($pesanan->ongkos_kirim) }}</strong></div>
                    <div class="info-row"><span>Kurir petugas</span><strong>{{ $pesanan->kurir_nama_petugas ?: ($pesanan->kurir?->nama ?? '-') }}</strong></div>
                    <div class="info-row"><span>Telepon kurir</span><strong>{{ $pesanan->kurir_telepon ?: '-' }}</strong></div>
                </div>
            </section>

            @if (in_array($pesanan->status, [\App\Support\StatusPesanan::DIPROSES, \App\Support\StatusPesanan::DIKIRIM], true))
                <section class="card">
                    <div class="card-header">
                        <div>
                            <h2 class="card-title">Kirim Posisi Kurir</h2>
                            <p class="card-sub">Koordinat ini tampil di peta pelacakan aplikasi pelanggan.</p>
                        </div>
                    </div>
                    <form method="POST" action="{{ route('kurir.pesanan.tracking', $pesanan) }}">
                        @csrf
                        @method('PATCH')
                        <div class="stack" style="gap: 10px;">
                            <div class="kurir-tracking-grid">
                                <div>
                                    <label class="cell-sub" for="kurir_latitude">Latitude</label>
                                    <input class="input-search" style="width: 100%;" id="kurir_latitude" type="number" step="0.000001" name="kurir_latitude" value="{{ old('kurir_latitude', $pesanan->kurir_latitude ?? $patokan['latitude']) }}" required>
                                </div>
                                <div>
                                    <label class="cell-sub" for="kurir_longitude">Longitude</label>
                                    <input class="input-search" style="width: 100%;" id="kurir_longitude" type="number" step="0.000001" name="kurir_longitude" value="{{ old('kurir_longitude', $pesanan->kurir_longitude ?? $patokan['longitude']) }}" required>
                                </div>
                            </div>
                            <div class="kurir-tracking-grid">
                                <div>
                                    <label class="cell-sub" for="estimasi_tiba_menit">Estimasi Tiba (menit)</label>
                                    <input class="input-search" style="width: 100%;" id="estimasi_tiba_menit" type="number" min="1" max="360" name="estimasi_tiba_menit" value="{{ old('estimasi_tiba_menit', $pesanan->estimasi_tiba_menit) }}" placeholder="Otomatis dari jarak">
                                </div>
                                <div>
                                    <label class="cell-sub" for="kurir_telepon">Nomor HP Kurir</label>
                                    <input class="input-search" style="width: 100%;" id="kurir_telepon" type="text" name="kurir_telepon" maxlength="30" value="{{ old('kurir_telepon', $pesanan->kurir_telepon ?: $user->phone) }}" placeholder="0812xxxxxxxx">
                                </div>
                            </div>
                            <div class="actions" style="flex-wrap: wrap;">
                                <button class="btn btn-sm btn-outline" type="button" id="tombol-lokasi-saya">Gunakan Lokasi Saya</button>
                                <button class="btn btn-sm btn-outline" type="button" onclick="setKoordinatKurir({{ $patokan['latitude'] }}, {{ $patokan['longitude'] }})">Patokan Toko</button>
                            </div>
                            <div id="peta-kurir" style="height: 220px; border-radius: 12px; border: 1px solid rgba(0,0,0,0.12); overflow: hidden;"></div>
                            <p class="cell-sub" id="info-lokasi" style="margin: 0;">Klik peta atau geser penanda untuk memilih posisi kurir.</p>
                            <button class="btn btn-primary btn-block" type="submit">Simpan Posisi Kurir</button>
                        </div>
                    </form>
                </section>

                @push('skrip')
                    <link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css" crossorigin="" />
                    <script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js" crossorigin=""></script>
                    <script>
                        (function () {
                            var tokoLat = {{ $patokan['latitude'] }};
                            var tokoLng = {{ $patokan['longitude'] }};
                            var tujuanLat = {{ $pesanan->latitude ?? 'null' }};
                            var tujuanLng = {{ $pesanan->longitude ?? 'null' }};
                            var latInput = document.getElementById('kurir_latitude');
                            var lngInput = document.getElementById('kurir_longitude');
                            var infoLokasi = document.getElementById('info-lokasi');
                            var kurirLat = parseFloat(latInput.value) || tokoLat;
                            var kurirLng = parseFloat(lngInput.value) || tokoLng;

                            var map = L.map('peta-kurir').setView([kurirLat, kurirLng], 14);
                            L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
                                maxZoom: 19,
                                attribution: '&copy; OpenStreetMap'
                            }).addTo(map);

                            L.circleMarker([tokoLat, tokoLng], {radius: 7, color: '#1f5d47', fillOpacity: 0.9}).addTo(map).bindPopup('Patokan Toko / Kurir');
                            if (tujuanLat !== null && tujuanLng !== null) {
                                L.circleMarker([tujuanLat, tujuanLng], {radius: 7, color: '#a5392f', fillOpacity: 0.9}).addTo(map).bindPopup('Titik Tujuan Pelanggan');
                            }
                            var markerKurir = L.marker([kurirLat, kurirLng], {draggable: true}).addTo(map).bindPopup('Posisi Kurir');

                            window.setKoordinatKurir = function (lat, lng) {
                                latInput.value = Number(lat).toFixed(6);
                                lngInput.value = Number(lng).toFixed(6);
                                markerKurir.setLatLng([lat, lng]);
                                map.panTo([lat, lng]);
                            };

                            map.on('click', function (e) {
                                window.setKoordinatKurir(e.latlng.lat, e.latlng.lng);
                            });
                            markerKurir.on('dragend', function () {
                                var pos = markerKurir.getLatLng();
                                window.setKoordinatKurir(pos.lat, pos.lng);
                            });

                            document.getElementById('tombol-lokasi-saya').addEventListener('click', function () {
                                if (!navigator.geolocation) {
                                    infoLokasi.textContent = 'Browser ini tidak mendukung geolokasi. Pilih titik di peta.';
                                    return;
                                }
                                infoLokasi.textContent = 'Mencari lokasi kamu...';
                                navigator.geolocation.getCurrentPosition(function (pos) {
                                    window.setKoordinatKurir(pos.coords.latitude, pos.coords.longitude);
                                    infoLokasi.textContent = 'Lokasi ditemukan. Tekan Simpan Posisi Kurir.';
                                }, function () {
                                    infoLokasi.textContent = 'Izin lokasi ditolak atau tidak tersedia. Pilih titik di peta.';
                                }, {enableHighAccuracy: true, timeout: 8000});
                            });
                        })();
                    </script>
                @endpush
            @endif
        </div>
    </div>
@endsection
