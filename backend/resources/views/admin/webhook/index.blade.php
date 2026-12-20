@extends('admin.layouts.app')

@section('judul', 'Log Notifikasi Pembayaran')

@section('konten')
    <div class="page-head">
        <div>
            <h1>Log Notifikasi Webhook Pembayaran</h1>
            <p>Rekaman seluruh callback Xendit masuk: verifikasi signature, status transaksi, dan deteksi duplikat (idempotensi).</p>
        </div>
    </div>

    <div class="grid stats stats-4">
        <div class="stat">
            <div class="stat-icon">@include('admin.partials.icon', ['nama' => 'wallet'])</div>
            <div class="stat-label">Total Webhook</div>
            <div class="stat-value">{{ number_format($totalSemua, 0, ',', '.') }}</div>
            <div class="stat-hint">Semua request callback masuk</div>
        </div>
        <div class="stat">
            <div class="stat-icon">@include('admin.partials.icon', ['nama' => 'check'])</div>
            <div class="stat-label">Signature Valid</div>
            <div class="stat-value">{{ number_format($totalValid, 0, ',', '.') }}</div>
            <div class="stat-hint">Token webhook cocok</div>
        </div>
        <div class="stat">
            <div class="stat-icon">@include('admin.partials.icon', ['nama' => 'alert'])</div>
            <div class="stat-label">Signature Ditolak</div>
            <div class="stat-value">{{ number_format($totalInvalid, 0, ',', '.') }}</div>
            <div class="stat-hint">Request palsu / 401</div>
        </div>
        <div class="stat">
            <div class="stat-icon">@include('admin.partials.icon', ['nama' => 'package'])</div>
            <div class="stat-label">Notifikasi Duplikat</div>
            <div class="stat-value">{{ number_format($totalDuplikat, 0, ',', '.') }}</div>
            <div class="stat-hint">Idempoten, tidak proses 2x</div>
        </div>
    </div>

    <form class="toolbar" method="GET" action="{{ route('admin.webhook.index') }}">
        <div class="grow">
            <input class="input-search" type="search" name="cari" value="{{ $cari }}" placeholder="Cari external_id, event_id, atau status...">
        </div>
        <div class="field" style="min-width: 190px;">
            <select name="filter">
                <option value="">Semua log</option>
                <option value="valid" @selected($filter === 'valid')>Signature Valid</option>
                <option value="invalid" @selected($filter === 'invalid')>Signature Invalid</option>
                <option value="duplikat" @selected($filter === 'duplikat')>Duplikat</option>
            </select>
        </div>
        <button class="btn btn-outline" type="submit">Terapkan</button>
        @if ($cari !== '' || $filter !== '')
            <a class="btn btn-ghost" href="{{ route('admin.webhook.index') }}">Reset</a>
        @endif
    </form>

    <section class="card">
        @if ($daftar->isEmpty())
            <div class="empty">
                <div class="empty-icon">@include('admin.partials.icon', ['nama' => 'wallet'])</div>
                <h3>Belum ada log webhook</h3>
                <p>Setiap callback Xendit yang masuk akan tercatat otomatis di tabel ini.</p>
            </div>
        @else
            <div class="table-wrap">
                <table>
                    <thead>
                        <tr>
                            <th>Waktu Terima</th>
                            <th>Order / External ID</th>
                            <th>Status Gateway</th>
                            <th>Verifikasi Signature</th>
                            <th>Idempotensi</th>
                            <th>HTTP &amp; Catatan</th>
                            <th>Payload</th>
                        </tr>
                    </thead>
                    <tbody>
                        @foreach ($daftar as $log)
                            <tr>
                                <td class="nowrap">
                                    <div>{{ $log->created_at?->format('d/m/Y H:i:s') }} WIB</div>
                                    <div class="cell-sub">{{ $log->ip_pengirim ?: '-' }}</div>
                                </td>
                                <td>
                                    <div class="cell-main">
                                        @if ($log->pesanan)
                                            <a href="{{ route('admin.pesanan.show', $log->pesanan) }}">{{ $log->external_id ?: $log->pesanan->nomor_pesanan }}</a>
                                        @else
                                            {{ $log->external_id ?: '-' }}
                                        @endif
                                    </div>
                                    <div class="cell-sub">Event: {{ $log->event_id ?: '-' }}</div>
                                </td>
                                <td>
                                    <span class="badge badge-neutral">{{ $log->status_transaksi ?: '-' }}</span>
                                </td>
                                <td>
                                    <span class="badge badge-{{ $log->signature_valid ? 'success' : 'danger' }}">
                                        {{ $log->signature_valid ? 'VALID' : 'INVALID' }}
                                    </span>
                                </td>
                                <td>
                                    @if ($log->duplikat)
                                        <span class="badge badge-warning">Duplikat (Diabaikan)</span>
                                    @elseif ($log->diproses)
                                        <span class="badge badge-primary">Diproses</span>
                                    @else
                                        <span class="badge badge-neutral">Tidak diubah</span>
                                    @endif
                                </td>
                                <td>
                                    <div class="cell-main">HTTP {{ $log->http_status }}</div>
                                    <div class="cell-sub">{{ $log->catatan ?: '-' }}</div>
                                </td>
                                <td>
                                    <details>
                                        <summary class="btn btn-sm btn-outline" style="display: inline-block; cursor: pointer;">JSON</summary>
                                        <pre style="margin-top: 8px; max-width: 280px; white-space: pre-wrap; font-size: 11px;">{{ json_encode($log->payload, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES) }}</pre>
                                    </details>
                                </td>
                            </tr>
                        @endforeach
                    </tbody>
                </table>
            </div>

            @include('admin.partials.pagination', ['paginator' => $daftar])
        @endif
    </section>
@endsection
