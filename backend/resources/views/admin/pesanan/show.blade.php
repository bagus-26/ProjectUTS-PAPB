@extends('admin.layouts.app')

@section('judul', 'Detail Pesanan')

@section('konten')
    @php
        $langkah = match ($pesanan->status) {
            \App\Support\StatusPesanan::MENUNGGU_PEMBAYARAN, \App\Support\StatusPesanan::MENUNGGU_KONFIRMASI => 0,
            \App\Support\StatusPesanan::DIBAYAR, \App\Support\StatusPesanan::DIPROSES => 1,
            \App\Support\StatusPesanan::DIKIRIM => 2,
            \App\Support\StatusPesanan::SELESAI => 3,
            default => 0,
        };
        $labelLangkah = ['Dibuat', 'Diracik', 'Dikirim', 'Selesai'];
    @endphp

    <div class="page-head">
        <div>
            <div class="actions" style="margin-bottom: 6px;">
                <a class="btn btn-sm btn-outline" href="{{ route('admin.pesanan.index') }}">← Kembali</a>
            </div>
            <h1>{{ $pesanan->nomor_pesanan }}</h1>
            <p>
                Dibuat {{ $pesanan->created_at?->format('d/m/Y H:i') }} WIB ·
                @include('admin.partials.status-badge', ['status' => $pesanan->status])
            </p>
        </div>
    </div>

    @if ($pesanan->status !== \App\Support\StatusPesanan::DIBATALKAN)
        <section class="card mb-16">
            <div class="card-header">
                <div>
                    <h2 class="card-title">Progres Pesanan</h2>
                    <p class="card-sub">Status mengikuti state machine API yang sama dengan aplikasi Flutter.</p>
                </div>
            </div>
            <div class="steps">
                @foreach ($labelLangkah as $index => $label)
                    @php
                        $selesai = $index < $langkah || $pesanan->status === \App\Support\StatusPesanan::SELESAI;
                        $aktif = $index === $langkah && $pesanan->status !== \App\Support\StatusPesanan::SELESAI;
                        $kelas = $selesai ? 'done' : ($aktif ? 'active' : '');
                    @endphp
                    <div class="step {{ $kelas }}">
                        <div class="bar"></div>
                        {{ $label }}
                    </div>
                @endforeach
            </div>
        </section>
    @endif

    <div class="grid detail-grid">
        <div class="stack">
            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Aksi Admin</h2>
                        <p class="card-sub">Hanya transisi status yang sah yang ditampilkan.</p>
                    </div>
                </div>

                @if (empty($transisi))
                    <div class="alert alert-info mb-0">
                        Pesanan berstatus <strong>{{ \App\Support\StatusPesanan::label($pesanan->status) }}</strong>.
                        Tidak ada perubahan status lanjutan yang dapat dilakukan.
                    </div>
                @else
                    <div class="actions">
                        @foreach ($transisi as $tujuan)
                            @php
                                $kelas = match ($tujuan) {
                                    \App\Support\StatusPesanan::DIBATALKAN => 'btn-danger',
                                    \App\Support\StatusPesanan::SELESAI, \App\Support\StatusPesanan::DIBAYAR => 'btn-success',
                                    default => 'btn-primary',
                                };
                                $konfirmasi = $tujuan === \App\Support\StatusPesanan::DIBATALKAN
                                    ? 'Batalkan pesanan ini? Stok produk akan dikembalikan otomatis.'
                                    : null;
                            @endphp
                            <form class="inline-form" method="POST" action="{{ route('admin.pesanan.status', $pesanan) }}"
                                  @if ($konfirmasi) data-konfirmasi="{{ $konfirmasi }}" @endif>
                                @csrf
                                @method('PATCH')
                                <input type="hidden" name="status" value="{{ $tujuan }}">
                                <button class="btn {{ $kelas }}" type="submit">
                                    {{ \App\Support\StatusPesanan::aksi($pesanan->status, $tujuan) }}
                                </button>
                            </form>
                        @endforeach
                    </div>
                @endif
            </section>

            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Rincian Menu</h2>
                        <p class="card-sub">{{ $pesanan->detail->count() }} baris menu dengan harga saat pembelian.</p>
                    </div>
                </div>

                <div class="table-wrap">
                    <table>
                        <thead>
                            <tr>
                                <th>Menu</th>
                                <th>Jumlah</th>
                                <th>Harga</th>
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
                                    <td class="nowrap">{{ \App\Support\Uang::rupiah($item->harga_satuan) }}</td>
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
                    @if ($pesanan->poin_diberikan > 0)
                        <div class="total-row">
                            <span class="muted">Poin diberikan</span>
                            <span>{{ number_format($pesanan->poin_diberikan, 0, ',', '.') }} poin</span>
                        </div>
                    @endif
                </div>
            </section>

            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Riwayat Perubahan Status (Audit Trail)</h2>
                        <p class="card-sub">Jejak waktu perubahan status pesanan oleh pelanggan, webhook gateway, maupun admin.</p>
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
                                    <th>Perubahan Status</th>
                                    <th>Aktor</th>
                                    <th>Catatan</th>
                                </tr>
                            </thead>
                            <tbody>
                                @foreach ($pesanan->riwayatStatus as $riwayat)
                                    <tr>
                                        <td class="nowrap">{{ $riwayat->created_at?->format('d/m/Y H:i:s') }} WIB</td>
                                        <td>
                                            @if ($riwayat->status_lama)
                                                <span class="badge badge-neutral">{{ \App\Support\StatusPesanan::label($riwayat->status_lama) }}</span>
                                                <span class="muted">→</span>
                                            @endif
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
                        <h2 class="card-title">Penerima</h2>
                    </div>
                </div>
                <div class="info-list">
                    <div class="info-row"><span>Nama</span><strong>{{ $pesanan->nama_penerima }}</strong></div>
                    <div class="info-row"><span>WhatsApp</span><strong>{{ $pesanan->phone ?: '-' }}</strong></div>
                    <div class="info-row"><span>Pelanggan</span><strong>{{ $pesanan->pelanggan?->nama ?? '-' }}</strong></div>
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
                            <span>Koordinat</span>
                            <strong>
                                <a href="https://www.google.com/maps?q={{ $pesanan->latitude }},{{ $pesanan->longitude }}"
                                   target="_blank" rel="noopener">Lihat di Google Maps</a>
                            </strong>
                        </div>
                    @endif
                </div>
            </section>

            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Pembayaran &amp; Pengiriman</h2>
                    </div>
                </div>
                <div class="info-list">
                    <div class="info-row"><span>Metode</span><strong>{{ $pesanan->metodePembayaran?->nama ?? '-' }}</strong></div>
                    <div class="info-row"><span>Kode</span><strong>{{ $pesanan->metodePembayaran?->kode ?? '-' }}</strong></div>
                    <div class="info-row"><span>Voucher</span><strong>{{ $pesanan->voucher?->promo?->code ?? 'Tanpa voucher' }}</strong></div>
                    <div class="info-row"><span>Diskon</span><strong>{{ \App\Support\Uang::rupiah($pesanan->discount_amount) }}</strong></div>
                    <div class="info-row"><span>Kurir</span><strong>{{ $pesanan->kurir?->nama ?? '-' }}</strong></div>
                    <div class="info-row"><span>Wilayah</span><strong>{{ $pesanan->kurir?->wilayah ?? '-' }}</strong></div>
                    <div class="info-row"><span>Ongkos kirim</span><strong>{{ \App\Support\Uang::rupiah($pesanan->ongkos_kirim) }}</strong></div>
                    @if ($pesanan->xendit_invoice_id)
                        <div class="info-row"><span>Invoice Xendit</span><strong>{{ $pesanan->xendit_invoice_id }}</strong></div>
                        <div class="info-row"><span>Status Xendit</span><strong>{{ $pesanan->xendit_status ?? '-' }}</strong></div>
                        @if ($pesanan->xendit_invoice_url)
                            <div class="info-row"><span>Halaman bayar</span><strong><a href="{{ $pesanan->xendit_invoice_url }}" target="_blank" rel="noopener">Buka</a></strong></div>
                        @endif
                    @endif
                </div>
            </section>

            @if (in_array($pesanan->status, [\App\Support\StatusPesanan::DIPROSES, \App\Support\StatusPesanan::DIKIRIM], true))
                <section class="card">
                    <div class="card-header">
                        <div>
                            <h2 class="card-title">Pelacakan Kurir</h2>
                            <p class="card-sub">Perbarui info petugas dan posisi kurir untuk aplikasi pelanggan.</p>
                        </div>
                    </div>
                    <form method="POST" action="{{ route('admin.pesanan.tracking', $pesanan) }}">
                        @csrf
                        @method('PATCH')
                        <div class="stack" style="gap: 10px;">
                            <div>
                                <label class="cell-sub" for="kurir_nama_petugas">Nama Petugas Kurir</label>
                                <input class="input-search" style="width: 100%;" id="kurir_nama_petugas" type="text" name="kurir_nama_petugas" value="{{ old('kurir_nama_petugas', $pesanan->kurir_nama_petugas) }}" placeholder="Contoh: Pak Joko">
                            </div>
                            <div>
                                <label class="cell-sub" for="kurir_telepon">Nomor HP Kurir</label>
                                <input class="input-search" style="width: 100%;" id="kurir_telepon" type="text" name="kurir_telepon" value="{{ old('kurir_telepon', $pesanan->kurir_telepon) }}" placeholder="0812xxxxxxxx">
                            </div>
                            <div>
                                <label class="cell-sub" for="estimasi_tiba_menit">Estimasi Tiba (menit)</label>
                                <input class="input-search" style="width: 100%;" id="estimasi_tiba_menit" type="number" min="1" max="360" name="estimasi_tiba_menit" value="{{ old('estimasi_tiba_menit', $pesanan->estimasi_tiba_menit) }}" placeholder="20">
                            </div>
                            <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 8px;">
                                <div>
                                    <label class="cell-sub" for="kurir_latitude">Latitude Kurir</label>
                                    <input class="input-search" style="width: 100%;" id="kurir_latitude" type="number" step="0.000001" name="kurir_latitude" value="{{ old('kurir_latitude', $pesanan->kurir_latitude) }}" placeholder="-7.9666">
                                </div>
                                <div>
                                    <label class="cell-sub" for="kurir_longitude">Longitude Kurir</label>
                                    <input class="input-search" style="width: 100%;" id="kurir_longitude" type="number" step="0.000001" name="kurir_longitude" value="{{ old('kurir_longitude', $pesanan->kurir_longitude) }}" placeholder="112.6326">
                                </div>
                            </div>
                            <button class="btn btn-primary btn-block" type="submit">Simpan Pelacakan</button>
                        </div>
                    </form>
                </section>
            @endif
        </div>
    </div>
@endsection
