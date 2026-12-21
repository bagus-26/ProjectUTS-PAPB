@extends('kurir.layouts.app')

@section('judul', 'Pengantaran Saya')

@section('konten')
    <div class="page-head">
        <div>
            <h1>Pengantaran Saya</h1>
            <p>
                Halo, <strong>{{ $user->name }}</strong>.
                @if ($kurir)
                    Wilayah tugas: <strong>{{ $kurir->nama }}</strong> ({{ $kurir->wilayah }}).
                @else
                    Kamu belum terhubung ke zona kurir tertentu.
                @endif
            </p>
        </div>
        <div class="actions">
            <a class="btn btn-outline" href="{{ route('kurir.dashboard') }}">Muat Ulang</a>
        </div>
    </div>

    <div class="grid stats">
        <div class="stat">
            <div class="stat-icon">@include('admin.partials.icon', ['nama' => 'package'])</div>
            <div class="stat-label">Pesanan Aktif</div>
            <div class="stat-value">{{ $aktif->count() }}</div>
            <div class="stat-hint">Dalam wilayah pengantaranmu</div>
        </div>
        <div class="stat">
            <div class="stat-icon">@include('admin.partials.icon', ['nama' => 'clock'])</div>
            <div class="stat-label">Siap Diantar</div>
            <div class="stat-value">{{ $jumlahDiproses }}</div>
            <div class="stat-hint">Pesanan sedang diproses dapur</div>
        </div>
        <div class="stat">
            <div class="stat-icon">@include('admin.partials.icon', ['nama' => 'receipt'])</div>
            <div class="stat-label">Sedang Diantar</div>
            <div class="stat-value">{{ $jumlahDikirim }}</div>
            <div class="stat-hint">Dalam perjalanan ke pelanggan</div>
        </div>
        <div class="stat">
            <div class="stat-icon">@include('admin.partials.icon', ['nama' => 'check'])</div>
            <div class="stat-label">Selesai Hari Ini</div>
            <div class="stat-value">{{ $selesaiHariIni }}</div>
            <div class="stat-hint">Pengantaran yang kamu selesaikan</div>
        </div>
    </div>

    <section class="card mb-16">
        <div class="card-header">
            <div>
                <h2 class="card-title">Daftar Pengantaran Aktif</h2>
                <p class="card-sub">Pesanan berstatus diproses atau dikirim yang dapat kamu tangani.</p>
            </div>
        </div>

        @if ($aktif->isEmpty())
            <div class="empty">
                <div class="empty-icon">@include('admin.partials.icon', ['nama' => 'inbox'])</div>
                <h3>Belum ada pengantaran aktif</h3>
                <p>Pesanan baru di wilayahmu akan muncul di sini setelah dibayar dan diproses dapur.</p>
            </div>
        @else
            <div class="kurir-order-list">
                @foreach ($aktif as $pesanan)
                    <div class="kurir-order-card">
                        <div style="flex: 1; min-width: 220px;">
                            <div style="display: flex; align-items: center; gap: 8px; flex-wrap: wrap; margin-bottom: 6px;">
                                <strong>{{ $pesanan->nomor_pesanan }}</strong>
                                @include('admin.partials.status-badge', ['status' => $pesanan->status])
                                @if ((int) $pesanan->kurir_user_id === (int) $user->id)
                                    <span class="badge badge-info">Ditugaskan ke saya</span>
                                @elseif ($pesanan->kurir_user_id === null)
                                    <span class="badge badge-neutral">Belum diambil</span>
                                @endif
                            </div>
                            <div style="font-weight: 600;">{{ $pesanan->nama_penerima }} · {{ $pesanan->phone ?: '-' }}</div>
                            <div class="alamat">
                                {{ $pesanan->street_address ?: $pesanan->alamat_penerima }}
                                @if ($pesanan->region) · {{ $pesanan->region }} @endif
                                @if ($pesanan->detail_note) · Patokan: {{ $pesanan->detail_note }} @endif
                            </div>
                            <div class="cell-sub" style="margin-top: 6px;">
                                {{ $pesanan->detail->count() }} menu · Total {{ \App\Support\Uang::rupiah($pesanan->total) }}
                                · {{ $pesanan->metodePembayaran?->nama ?? 'Pembayaran' }}
                            </div>
                        </div>

                        <div class="kurir-order-meta">
                            <div class="baris"><span>Zona</span><strong>{{ $pesanan->kurir?->nama ?? '-' }}</strong></div>
                            <div class="baris"><span>Dibuat</span><strong>{{ $pesanan->created_at?->format('d/m H:i') }}</strong></div>
                            <div class="baris"><span>Estimasi</span><strong>{{ $pesanan->estimasi_tiba_menit ? $pesanan->estimasi_tiba_menit.' menit' : '-' }}</strong></div>
                            <div class="actions" style="margin-top: 6px; justify-content: flex-end;">
                                @if ($pesanan->status === \App\Support\StatusPesanan::DIPROSES)
                                    <form class="inline-form" method="POST" action="{{ route('kurir.pesanan.status', $pesanan) }}" data-konfirmasi="Mulai antar pesanan ini sekarang?">
                                        @csrf
                                        @method('PATCH')
                                        <input type="hidden" name="status" value="{{ \App\Support\StatusPesanan::DIKIRIM }}">
                                        <button class="btn btn-sm btn-primary" type="submit">Mulai Antar</button>
                                    </form>
                                @elseif ($pesanan->status === \App\Support\StatusPesanan::DIKIRIM)
                                    <form class="inline-form" method="POST" action="{{ route('kurir.pesanan.status', $pesanan) }}" data-konfirmasi="Tandai pesanan ini sudah diterima pelanggan?">
                                        @csrf
                                        @method('PATCH')
                                        <input type="hidden" name="status" value="{{ \App\Support\StatusPesanan::SELESAI }}">
                                        <button class="btn btn-sm btn-success" type="submit">Selesaikan</button>
                                    </form>
                                @endif
                                <a class="btn btn-sm btn-outline" href="{{ route('kurir.pesanan.show', $pesanan) }}">Detail</a>
                            </div>
                        </div>
                    </div>
                @endforeach
            </div>
        @endif
    </section>

    <section class="card">
        <div class="card-header">
            <div>
                <h2 class="card-title">Riwayat Pengantaran Terakhir</h2>
                <p class="card-sub">Sepuluh pesanan terakhir yang pernah kamu antar.</p>
            </div>
        </div>

        @if ($riwayat->isEmpty())
            <div class="empty">
                <h3>Belum ada riwayat</h3>
                <p>Pesanan yang kamu selesaikan atau batalkan akan tercatat di sini.</p>
            </div>
        @else
            <div class="table-wrap">
                <table>
                    <thead>
                        <tr>
                            <th>Pesanan</th>
                            <th>Penerima</th>
                            <th>Total</th>
                            <th>Status</th>
                            <th>Waktu</th>
                            <th class="text-right">Detail</th>
                        </tr>
                    </thead>
                    <tbody>
                        @foreach ($riwayat as $pesanan)
                            <tr>
                                <td>
                                    <div class="cell-main">{{ $pesanan->nomor_pesanan }}</div>
                                    <div class="cell-sub">{{ $pesanan->kurir?->nama ?? '-' }}</div>
                                </td>
                                <td>{{ $pesanan->nama_penerima }}</td>
                                <td class="nowrap">{{ \App\Support\Uang::rupiah($pesanan->total) }}</td>
                                <td>@include('admin.partials.status-badge', ['status' => $pesanan->status])</td>
                                <td class="cell-sub nowrap">{{ $pesanan->updated_at?->format('d/m/Y H:i') }}</td>
                                <td class="text-right">
                                    <a class="btn btn-sm btn-outline" href="{{ route('kurir.pesanan.show', $pesanan) }}">Detail</a>
                                </td>
                            </tr>
                        @endforeach
                    </tbody>
                </table>
            </div>
        @endif
    </section>
@endsection
