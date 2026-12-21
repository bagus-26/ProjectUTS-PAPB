@extends('admin.layouts.app')

@section('judul', 'Ulasan & Pembatalan')

@section('konten')
    <div class="page-head">
        <div>
            <h1>Ulasan &amp; Pembatalan</h1>
            <p>Pantau alasan pembatalan pesanan beserta evaluasi admin, serta ulasan bintang &amp; foto makanan dari pelanggan.</p>
        </div>
        <form class="toolbar" method="GET" action="{{ route('admin.ulasan.index') }}" style="margin: 0; gap: 8px; flex-wrap: wrap;">
            <input type="hidden" name="tab" value="{{ $tab }}">
            @if ($aktor !== '')
                <input type="hidden" name="aktor" value="{{ $aktor }}">
            @endif
            <input class="input-search" style="width: 240px;" type="search" name="cari" value="{{ $cari }}" placeholder="Cari pesanan, menu, atau komentar...">
            <button class="btn btn-outline" type="submit">Cari</button>
            @if ($cari !== '' || $aktor !== '')
                <a class="btn btn-outline" href="{{ route('admin.ulasan.index', ['tab' => $tab]) }}">Reset</a>
            @endif
        </form>
    </div>

    <div class="grid" style="grid-template-columns: repeat(auto-fit, minmax(170px, 1fr)); gap: 12px; margin-bottom: 16px;">
        <div class="card" style="padding: 14px;">
            <div class="cell-sub">Total Dibatalkan</div>
            <div style="font-size: 22px; font-weight: 800; color: var(--red, #c62828);">{{ $statistik['total_batal'] }}</div>
        </div>
        <div class="card" style="padding: 14px;">
            <div class="cell-sub">Batal oleh Pelanggan</div>
            <div style="font-size: 22px; font-weight: 800;">{{ $statistik['batal_pelanggan'] }}</div>
        </div>
        <div class="card" style="padding: 14px;">
            <div class="cell-sub">Batal oleh Admin</div>
            <div style="font-size: 22px; font-weight: 800;">{{ $statistik['batal_admin'] }}</div>
        </div>
        <div class="card" style="padding: 14px;">
            <div class="cell-sub">Total Ulasan Menu</div>
            <div style="font-size: 22px; font-weight: 800; color: var(--brand);">{{ $statistik['total_ulasan'] }}</div>
        </div>
        <div class="card" style="padding: 14px;">
            <div class="cell-sub">Ulasan dengan Foto</div>
            <div style="font-size: 22px; font-weight: 800; color: var(--green, #2e7d32);">{{ $statistik['ulasan_foto'] }}</div>
        </div>
    </div>

    <div class="filters">
        <a class="filter-chip {{ $tab === 'semua' ? 'active' : '' }}" href="{{ route('admin.ulasan.index', array_filter(['tab' => 'semua', 'cari' => $cari])) }}">Semua</a>
        <a class="filter-chip {{ $tab === 'pembatalan' ? 'active' : '' }}" href="{{ route('admin.ulasan.index', array_filter(['tab' => 'pembatalan', 'cari' => $cari])) }}">
            Ulasan Pembatalan <span class="count">{{ $statistik['total_batal'] }}</span>
        </a>
        <a class="filter-chip {{ $tab === 'produk' ? 'active' : '' }}" href="{{ route('admin.ulasan.index', array_filter(['tab' => 'produk', 'cari' => $cari])) }}">
            Ulasan &amp; Foto Makanan <span class="count">{{ $statistik['total_ulasan'] }}</span>
        </a>
    </div>

    <div class="stack">
        @if ($daftarPermintaanBatal->isNotEmpty())
            <section class="card" style="border-left: 4px solid #8a621b;">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Pengajuan Pembatalan Menunggu Konfirmasi</h2>
                        <p class="card-sub">Pelanggan mengajukan pembatalan setelah pembayaran. Tinjau detail untuk menyetujui &amp; refund atau menolak.</p>
                    </div>
                </div>
                <div class="table-wrap">
                    <table>
                        <thead>
                            <tr>
                                <th>Pesanan</th>
                                <th>Diajukan</th>
                                <th>Alasan &amp; Rekening</th>
                                <th class="text-right">Aksi</th>
                            </tr>
                        </thead>
                        <tbody>
                            @foreach ($daftarPermintaanBatal as $permintaan)
                                <tr>
                                    <td>
                                        <div class="cell-main">{{ $permintaan->nomor_pesanan }}</div>
                                        <div class="cell-sub">{{ $permintaan->nama_penerima }} · {{ \App\Support\Uang::rupiah($permintaan->total) }}</div>
                                    </td>
                                    <td class="nowrap">
                                        {{ $permintaan->permintaan_batal_pada?->format('d/m/Y H:i') ?? '-' }} WIB
                                        <div class="cell-sub">Status: {{ \App\Support\StatusPesanan::label($permintaan->status) }}</div>
                                    </td>
                                    <td style="min-width: 220px;">
                                        <div style="font-weight: 600;">{{ $permintaan->permintaan_batal_alasan ?: 'Tanpa alasan' }}</div>
                                        <div class="cell-sub">Tujuan: {{ $permintaan->permintaan_batal_rekening ?: 'Ikut metode pembayaran awal' }}</div>
                                    </td>
                                    <td class="text-right">
                                        <a class="btn btn-sm btn-primary" href="{{ route('admin.pesanan.show', $permintaan) }}">Tinjau</a>
                                    </td>
                                </tr>
                            @endforeach
                        </tbody>
                    </table>
                </div>
            </section>
        @endif

        @if ($tab === 'semua' || $tab === 'pembatalan')
            <section class="card">
                <div class="card-header" style="flex-wrap: wrap; gap: 10px;">
                    <div>
                        <h2 class="card-title">Ulasan Pembatalan Pesanan</h2>
                        <p class="card-sub">Daftar pesanan yang dibatalkan beserta alasan pelanggan/admin dan catatan tindak lanjut.</p>
                    </div>
                    <div class="actions">
                        <a class="btn btn-sm {{ $aktor === '' ? 'btn-primary' : 'btn-outline' }}" href="{{ route('admin.ulasan.index', array_filter(['tab' => $tab, 'cari' => $cari])) }}">Semua Aktor</a>
                        <a class="btn btn-sm {{ $aktor === 'pelanggan' ? 'btn-primary' : 'btn-outline' }}" href="{{ route('admin.ulasan.index', array_filter(['tab' => $tab, 'cari' => $cari, 'aktor' => 'pelanggan'])) }}">Pelanggan</a>
                        <a class="btn btn-sm {{ $aktor === 'admin' ? 'btn-primary' : 'btn-outline' }}" href="{{ route('admin.ulasan.index', array_filter(['tab' => $tab, 'cari' => $cari, 'aktor' => 'admin'])) }}">Admin</a>
                    </div>
                </div>

                @if ($daftarPembatalan->isEmpty())
                    <div class="empty">
                        <h3>Belum ada pembatalan pesanan</h3>
                        <p>Belum ada pesanan berstatus dibatalkan yang cocok dengan filter ini.</p>
                    </div>
                @else
                    <div class="table-wrap">
                        <table>
                            <thead>
                                <tr>
                                    <th>Pesanan</th>
                                    <th>Oleh / Waktu</th>
                                    <th>Ulasan / Alasan Pembatalan</th>
                                    <th>Catatan Evaluasi Admin</th>
                                    <th class="text-right">Detail</th>
                                </tr>
                            </thead>
                            <tbody>
                                @foreach ($daftarPembatalan as $pesanan)
                                    <tr>
                                        <td>
                                            <div class="cell-main">{{ $pesanan->nomor_pesanan }}</div>
                                            <div class="cell-sub">{{ $pesanan->nama_penerima }} · {{ \App\Support\Uang::rupiah($pesanan->total) }}</div>
                                        </td>
                                        <td>
                                            <span class="badge badge-{{ $pesanan->dibatalkan_oleh === 'admin' ? 'warning' : 'danger' }}">
                                                {{ ucfirst($pesanan->dibatalkan_oleh ?? 'sistem') }}
                                            </span>
                                            <div class="cell-sub nowrap" style="margin-top: 4px;">
                                                {{ ($pesanan->dibatalkan_pada ?? $pesanan->updated_at)?->format('d/m/Y H:i') }} WIB
                                            </div>
                                        </td>
                                        <td style="min-width: 220px;">
                                            <div style="font-weight: 600;">{{ $pesanan->alasan_pembatalan ?: 'Tidak ada keterangan pembatalan.' }}</div>
                                        </td>
                                        <td style="min-width: 260px;">
                                            <form method="POST" action="{{ route('admin.pesanan.ulasan-pembatalan', $pesanan) }}" style="display: flex; gap: 6px; align-items: center;">
                                                @csrf
                                                @method('PATCH')
                                                <input class="input-search" style="flex: 1; min-width: 150px;" type="text" name="catatan_admin_pembatalan" value="{{ $pesanan->catatan_admin_pembatalan }}" placeholder="Tulis tindak lanjut admin...">
                                                <button class="btn btn-sm btn-primary" type="submit">Simpan</button>
                                            </form>
                                        </td>
                                        <td class="text-right">
                                            <a class="btn btn-sm btn-outline" href="{{ route('admin.pesanan.show', $pesanan) }}">Detail</a>
                                        </td>
                                    </tr>
                                @endforeach
                            </tbody>
                        </table>
                    </div>

                    @include('admin.partials.pagination', ['paginator' => $daftarPembatalan])
                @endif
            </section>
        @endif

        @if ($tab === 'semua' || $tab === 'produk')
            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Ulasan &amp; Foto Makanan</h2>
                        <p class="card-sub">Penilaian bintang (1–5) beserta komentar dan foto kamera/galeri dari pelanggan.</p>
                    </div>
                </div>

                @if ($daftarUlasan->isEmpty())
                    <div class="empty">
                        <h3>Belum ada ulasan menu</h3>
                        <p>Ulasan pelanggan akan tampil di sini setelah dikirim melalui aplikasi.</p>
                    </div>
                @else
                    <div class="table-wrap">
                        <table>
                            <thead>
                                <tr>
                                    <th>Menu</th>
                                    <th>Pelanggan</th>
                                    <th>Rating &amp; Komentar</th>
                                    <th>Foto / Video</th>
                                    <th>Waktu</th>
                                </tr>
                            </thead>
                            <tbody>
                                @foreach ($daftarUlasan as $ulasan)
                                    <tr>
                                        <td>
                                            <div class="cell-main">{{ $ulasan->produk?->nama ?? 'Menu #'.$ulasan->produk_id }}</div>
                                            @if ($ulasan->pesanan)
                                                <div class="cell-sub">
                                                    <a href="{{ route('admin.pesanan.show', $ulasan->pesanan) }}">{{ $ulasan->pesanan->nomor_pesanan }}</a>
                                                </div>
                                            @endif
                                        </td>
                                        <td>{{ $ulasan->pelanggan?->nama ?? 'Pelanggan' }}</td>
                                        <td style="min-width: 240px;">
                                            <span class="badge badge-warning">{{ $ulasan->rating }} ★</span>
                                            <div class="cell-sub" style="margin-top: 4px;">{{ $ulasan->komentar ?: 'Tanpa komentar teks.' }}</div>
                                        </td>
                                        <td>
                                            @if ($ulasan->foto_url || $ulasan->video_url)
                                                <div style="display: flex; gap: 8px; align-items: center; flex-wrap: wrap;">
                                                    @if ($ulasan->foto_url)
                                                        <a href="{{ $ulasan->foto_url }}" target="_blank" rel="noopener" title="Buka foto penuh">
                                                            <img src="{{ $ulasan->foto_url }}" alt="Foto ulasan {{ $ulasan->produk?->nama }}" style="width: 68px; height: 68px; object-fit: cover; border-radius: 10px; border: 1px solid rgba(0,0,0,0.1);">
                                                        </a>
                                                    @endif
                                                    @if ($ulasan->video_url)
                                                        <video src="{{ $ulasan->video_url }}" controls preload="metadata" style="width: 120px; height: 68px; border-radius: 10px; background: #000;"></video>
                                                    @endif
                                                </div>
                                            @else
                                                <span class="cell-sub">-</span>
                                            @endif
                                        </td>
                                        <td class="cell-sub nowrap">{{ $ulasan->created_at?->format('d/m/Y H:i') }} WIB</td>
                                    </tr>
                                @endforeach
                            </tbody>
                        </table>
                    </div>

                    @include('admin.partials.pagination', ['paginator' => $daftarUlasan])
                @endif
            </section>
        @endif
    </div>
@endsection
