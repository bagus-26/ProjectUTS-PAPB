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
        $labelLangkah = ['Dibuat', 'Diproses', 'Dikirim', 'Selesai'];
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
                    <div class="stack" style="gap: 12px;">
                        <div class="actions">
                            @foreach ($transisi as $tujuan)
                                @if ($tujuan !== \App\Support\StatusPesanan::DIBATALKAN)
                                    @php
                                        $kelas = match ($tujuan) {
                                            \App\Support\StatusPesanan::SELESAI, \App\Support\StatusPesanan::DIBAYAR => 'btn-success',
                                            default => 'btn-primary',
                                        };
                                    @endphp
                                    <form class="inline-form" method="POST" action="{{ route('admin.pesanan.status', $pesanan) }}">
                                        @csrf
                                        @method('PATCH')
                                        <input type="hidden" name="status" value="{{ $tujuan }}">
                                        <button class="btn {{ $kelas }}" type="submit">
                                            {{ \App\Support\StatusPesanan::aksi($pesanan->status, $tujuan) }}
                                        </button>
                                    </form>
                                @endif
                            @endforeach
                        </div>

                        @if (in_array(\App\Support\StatusPesanan::DIBATALKAN, $transisi, true))
                            <form method="POST" action="{{ route('admin.pesanan.status', $pesanan) }}"
                                  data-konfirmasi="Batalkan pesanan ini? Stok produk akan dikembalikan otomatis."
                                  style="padding: 12px; border-radius: 12px; background: rgba(198, 40, 40, 0.06); border: 1px solid rgba(198, 40, 40, 0.2);">
                                @csrf
                                @method('PATCH')
                                <input type="hidden" name="status" value="{{ \App\Support\StatusPesanan::DIBATALKAN }}">
                                <label class="cell-sub" for="alasan_pembatalan_admin" style="display: block; margin-bottom: 6px; font-weight: 700;">
                                    Ulasan / Alasan Pembatalan Pesanan
                                </label>
                                <div style="display: flex; gap: 8px; flex-wrap: wrap;">
                                    <input class="input-search" style="flex: 1; min-width: 220px;" id="alasan_pembatalan_admin" type="text" name="alasan_pembatalan" maxlength="500" placeholder="Contoh: Stok habis / Di luar jangkauan kurir / Permintaan pembeli">
                                    <button class="btn btn-danger" type="submit">
                                        {{ \App\Support\StatusPesanan::aksi($pesanan->status, \App\Support\StatusPesanan::DIBATALKAN) }}
                                    </button>
                                </div>
                            </form>
                        @endif
                    </div>
                @endif
            </section>

            @if ($pesanan->permintaan_batal_status === 'menunggu' && $pesanan->status !== \App\Support\StatusPesanan::DIBATALKAN)
                <section class="card" style="border-left: 4px solid #8a621b;">
                    <div class="card-header">
                        <div>
                            <h2 class="card-title">Pengajuan Pembatalan Pelanggan</h2>
                            <p class="card-sub">Pelanggan mengajukan pembatalan setelah pembayaran. Setujui untuk membatalkan pesanan sekaligus memproses refund.</p>
                        </div>
                    </div>
                    <div class="info-list" style="margin-bottom: 12px;">
                        <div class="info-row"><span>Diajukan pada</span><strong>{{ $pesanan->permintaan_batal_pada?->format('d/m/Y H:i') }} WIB</strong></div>
                        <div class="info-row"><span>Alasan pelanggan</span><strong>{{ $pesanan->permintaan_batal_alasan ?: '-' }}</strong></div>
                        <div class="info-row"><span>Rekening / e-wallet tujuan</span><strong>{{ $pesanan->permintaan_batal_rekening ?: 'Ikut metode pembayaran awal' }}</strong></div>
                        <div class="info-row"><span>Nominal refund</span><strong>{{ \App\Support\Uang::rupiah($pesanan->total) }}</strong></div>
                    </div>
                    <div class="stack" style="gap: 12px;">
                        <form method="POST" action="{{ route('admin.pesanan.pembatalan.setujui', $pesanan) }}" data-konfirmasi="Setujui pembatalan dan proses refund pesanan ini?">
                            @csrf
                            @method('PATCH')
                            <div class="field">
                                <label for="catatan_setujui">Catatan Admin (opsional)</label>
                                <input id="catatan_setujui" type="text" name="catatan_admin" maxlength="500" value="{{ old('catatan_admin') }}" placeholder="Contoh: Stok habis dikonfirmasi dapur">
                            </div>
                            <button class="btn btn-success btn-block" type="submit">Setujui &amp; Refund</button>
                        </form>
                        <form method="POST" action="{{ route('admin.pesanan.pembatalan.tolak', $pesanan) }}" data-konfirmasi="Tolak pengajuan pembatalan pelanggan ini?">
                            @csrf
                            @method('PATCH')
                            <div class="field">
                                <label for="catatan_tolak">Alasan Penolakan (wajib)</label>
                                <input id="catatan_tolak" type="text" name="catatan_admin" maxlength="500" value="{{ old('catatan_admin') }}" required placeholder="Contoh: Pesanan sudah mulai diantar kurir">
                            </div>
                            <button class="btn btn-outline btn-block" type="submit">Tolak Pengajuan</button>
                        </form>
                    </div>
                </section>
            @endif

            @if ($pesanan->status === \App\Support\StatusPesanan::DIBATALKAN && $pesanan->memerlukanRefund())
                <section class="card" style="border-left: 4px solid #345c86;">
                    <div class="card-header">
                        <div>
                            <h2 class="card-title">Refund / Pengembalian Dana</h2>
                            <p class="card-sub">Pesanan dibatalkan setelah dibayar. Pantau atau selesaikan pengembalian dana pelanggan.</p>
                        </div>
                        <span class="badge badge-{{ \App\Support\StatusPesanan::nadaRefund($pesanan->refund_status) }}">
                            {{ \App\Support\StatusPesanan::labelRefund($pesanan->refund_status) }}
                        </span>
                    </div>
                    <div class="info-list" style="margin-bottom: 12px;">
                        <div class="info-row"><span>Nominal refund</span><strong>{{ \App\Support\Uang::rupiah((int) ($pesanan->refund_amount ?? $pesanan->total)) }}</strong></div>
                        <div class="info-row"><span>Metode</span><strong>{{ $pesanan->refund_method ?: '-' }}</strong></div>
                        <div class="info-row"><span>Referensi Xendit</span><strong>{{ $pesanan->xendit_refund_id ?: '-' }}</strong></div>
                        <div class="info-row"><span>Rekening / e-wallet tujuan</span><strong>{{ $pesanan->refund_rekening_tujuan ?: ($pesanan->permintaan_batal_rekening ?: '-') }}</strong></div>
                        @if ($pesanan->refund_failure_reason)
                            <div class="info-row"><span>Kendala</span><strong style="color: var(--red);">{{ $pesanan->refund_failure_reason }}</strong></div>
                        @endif
                        @if ($pesanan->refund_catatan_admin)
                            <div class="info-row"><span>Catatan admin</span><strong>{{ $pesanan->refund_catatan_admin }}</strong></div>
                        @endif
                        @if ($pesanan->refunded_at)
                            <div class="info-row"><span>Dikembalikan pada</span><strong>{{ $pesanan->refunded_at->format('d/m/Y H:i') }} WIB</strong></div>
                        @endif
                    </div>
                    @if ($pesanan->refund_status !== 'berhasil')
                        <div class="stack" style="gap: 12px;">
                            <form method="POST" action="{{ route('admin.pesanan.refund.proses', $pesanan) }}" data-konfirmasi="Proses / coba ulang refund otomatis Xendit untuk pesanan ini?">
                                @csrf
                                @method('PATCH')
                                <button class="btn btn-primary btn-block" type="submit">
                                    {{ $pesanan->refund_status === null ? 'Proses Refund via Xendit' : 'Coba Refund Xendit Lagi' }}
                                </button>
                            </form>
                            <form method="POST" action="{{ route('admin.pesanan.refund.manual', $pesanan) }}" data-konfirmasi="Tandai refund manual pesanan ini sebagai selesai?">
                                @csrf
                                @method('PATCH')
                                <div class="stack" style="gap: 8px;">
                                    <div class="field">
                                        <label for="rekening_manual">Rekening / E-Wallet Tujuan (opsional)</label>
                                        <input id="rekening_manual" type="text" name="rekening_tujuan" maxlength="150" value="{{ old('rekening_tujuan', $pesanan->refund_rekening_tujuan ?: $pesanan->permintaan_batal_rekening) }}" placeholder="Contoh: BCA 1234567890 a.n. Pelanggan">
                                    </div>
                                    <div class="field">
                                        <label for="catatan_manual">Catatan Transfer / Bukti Refund Manual (wajib)</label>
                                        <input id="catatan_manual" type="text" name="catatan" maxlength="500" value="{{ old('catatan') }}" required placeholder="Contoh: Ditransfer manual via BCA, ref TRX-001">
                                    </div>
                                    <button class="btn btn-outline btn-block" type="submit">Selesaikan Refund Manual</button>
                                </div>
                            </form>
                        </div>
                    @endif
                </section>
            @endif

            @if ($pesanan->status === \App\Support\StatusPesanan::DIBATALKAN)
                <section class="card" style="border-left: 4px solid #c62828;">
                    <div class="card-header">
                        <div>
                            <h2 class="card-title">Ulasan Pembatalan Pesanan</h2>
                            <p class="card-sub">
                                Dibatalkan oleh <strong>{{ ucfirst($pesanan->dibatalkan_oleh ?? 'sistem') }}</strong>
                                pada {{ ($pesanan->dibatalkan_pada ?? $pesanan->updated_at)?->format('d/m/Y H:i') }} WIB.
                                @if ($pesanan->permintaan_batal_status)
                                    <br>Pengajuan pelanggan: <strong>{{ ucfirst($pesanan->permintaan_batal_status) }}</strong>@if ($pesanan->permintaan_batal_catatan_admin) · {{ $pesanan->permintaan_batal_catatan_admin }}@endif
                                @endif
                            </p>
                        </div>
                    </div>
                    <form method="POST" action="{{ route('admin.pesanan.ulasan-pembatalan', $pesanan) }}">
                        @csrf
                        @method('PATCH')
                        <div class="stack" style="gap: 10px;">
                            <div>
                                <label class="cell-sub" for="alasan_pembatalan_edit">Alasan Pembatalan</label>
                                <input class="input-search" style="width: 100%;" id="alasan_pembatalan_edit" type="text" name="alasan_pembatalan" maxlength="500" value="{{ old('alasan_pembatalan', $pesanan->alasan_pembatalan) }}" placeholder="Alasan pembatalan...">
                            </div>
                            <div>
                                <label class="cell-sub" for="catatan_admin_pembatalan_edit">Catatan Evaluasi / Tindak Lanjut Admin</label>
                                <textarea class="input-search" style="width: 100%; min-height: 70px;" id="catatan_admin_pembatalan_edit" name="catatan_admin_pembatalan" maxlength="500" placeholder="Contoh: Dana sudah dikonfirmasi / Stok menu diperbarui...">{{ old('catatan_admin_pembatalan', $pesanan->catatan_admin_pembatalan) }}</textarea>
                            </div>
                            <button class="btn btn-primary" type="submit">Simpan Ulasan Pembatalan</button>
                        </div>
                    </form>
                </section>
            @endif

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

            @if ($pesanan->ulasan->isNotEmpty())
                <section class="card">
                    <div class="card-header">
                        <div>
                            <h2 class="card-title">Ulasan Menu Pelanggan</h2>
                            <p class="card-sub">Rating bintang dan foto yang dikirim pelanggan untuk pesanan ini.</p>
                        </div>
                    </div>
                    <div class="stack" style="gap: 10px;">
                        @foreach ($pesanan->ulasan as $ulasan)
                            <div style="display: flex; gap: 12px; align-items: flex-start; padding: 10px; border-radius: 12px; background: rgba(0,0,0,0.03);">
                                @if ($ulasan->foto_url)
                                    <a href="{{ $ulasan->foto_url }}" target="_blank" rel="noopener">
                                        <img src="{{ $ulasan->foto_url }}" alt="Foto ulasan" style="width: 64px; height: 64px; object-fit: cover; border-radius: 10px;">
                                    </a>
                                @endif
                                @if ($ulasan->video_url)
                                    <video src="{{ $ulasan->video_url }}" controls preload="metadata" style="width: 120px; height: 64px; border-radius: 10px; background: #000;"></video>
                                @endif
                                <div>
                                    <div style="font-weight: 700;">{{ $ulasan->produk?->nama ?? 'Menu #'.$ulasan->produk_id }} · <span class="badge badge-warning">{{ $ulasan->rating }} ★</span></div>
                                    <div class="cell-sub">{{ $ulasan->komentar ?: 'Tanpa komentar teks.' }}</div>
                                </div>
                            </div>
                        @endforeach
                    </div>
                </section>
            @endif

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
                    <div class="info-row"><span>Patokan asal</span><strong>{{ $patokan['nama'] }} ({{ number_format($patokan['latitude'], 4) }}, {{ number_format($patokan['longitude'], 4) }})</strong></div>
                    @if ($jarakTokoKeTujuan !== null)
                        <div class="info-row"><span>Jarak patokan → tujuan</span><strong>{{ number_format($jarakTokoKeTujuan, 1) }} km</strong></div>
                    @endif
                    @if ($jarakKurirKeTujuan !== null)
                        <div class="info-row"><span>Jarak kurir → tujuan</span><strong>{{ number_format($jarakKurirKeTujuan, 1) }} km</strong></div>
                    @endif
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
                                    <input class="input-search" style="width: 100%;" id="kurir_latitude" type="number" step="0.000001" name="kurir_latitude" value="{{ old('kurir_latitude', $pesanan->kurir_latitude ?? $patokan['latitude']) }}" placeholder="-7.9912">
                                </div>
                                <div>
                                    <label class="cell-sub" for="kurir_longitude">Longitude Kurir</label>
                                    <input class="input-search" style="width: 100%;" id="kurir_longitude" type="number" step="0.000001" name="kurir_longitude" value="{{ old('kurir_longitude', $pesanan->kurir_longitude ?? $patokan['longitude']) }}" placeholder="112.6208">
                                </div>
                            </div>
                            <div class="actions" style="flex-wrap: wrap;">
                                <button class="btn btn-sm btn-outline" type="button" onclick="setKoordinatKurir({{ $patokan['latitude'] }}, {{ $patokan['longitude'] }})">Patokan Toko</button>
                                @if ($pesanan->latitude !== null && $pesanan->longitude !== null)
                                    <button class="btn btn-sm btn-outline" type="button" onclick="setKoordinatKurir({{ round(($patokan['latitude'] + $pesanan->latitude) / 2, 6) }}, {{ round(($patokan['longitude'] + $pesanan->longitude) / 2, 6) }})">Tengah Rute</button>
                                    <button class="btn btn-sm btn-outline" type="button" onclick="setKoordinatKurir({{ round($patokan['latitude'] + ($pesanan->latitude - $patokan['latitude']) * 0.85, 6) }}, {{ round($patokan['longitude'] + ($pesanan->longitude - $patokan['longitude']) * 0.85, 6) }})">Dekat Tujuan</button>
                                @endif
                            </div>
                            <div id="peta-kurir-admin" style="height: 210px; border-radius: 12px; border: 1px solid rgba(0,0,0,0.12); overflow: hidden;"></div>
                            <p class="cell-sub" style="margin: 0;">Klik peta untuk memindahkan koordinat kurir secara langsung.</p>
                            <button class="btn btn-primary btn-block" type="submit">Simpan Pelacakan</button>
                        </div>
                    </form>
                </section>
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
                        var kurirLat = parseFloat(latInput.value) || tokoLat;
                        var kurirLng = parseFloat(lngInput.value) || tokoLng;

                        var map = L.map('peta-kurir-admin').setView([kurirLat, kurirLng], 14);
                        L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
                            maxZoom: 19,
                            attribution: '&copy; OpenStreetMap'
                        }).addTo(map);

                        L.circleMarker([tokoLat, tokoLng], {radius: 7, color: '#5d4037', fillOpacity: 0.9}).addTo(map).bindPopup('Patokan Toko / Kurir');
                        if (tujuanLat !== null && tujuanLng !== null) {
                            L.circleMarker([tujuanLat, tujuanLng], {radius: 7, color: '#2e7d32', fillOpacity: 0.9}).addTo(map).bindPopup('Titik Tujuan Pelanggan');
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
                    })();
                </script>
            @endif
        </div>
    </div>
@endsection
