@extends('admin.layouts.app')

@section('judul', 'Kelola Produk')

@section('konten')
    <div class="page-head">
        <div>
            <h1>Kelola Produk</h1>
            <p>CRUD menu yang sama dengan halaman Kelola Produk &amp; Box Penawaran Spesial di aplikasi Flutter.</p>
        </div>
        <div class="actions">
            <a class="btn btn-outline" href="{{ route('admin.produk.create', ['penawaran_spesial' => 1]) }}">
                + Menu Penawaran Spesial
            </a>
            <a class="btn btn-primary" href="{{ route('admin.produk.create') }}">+ Tambah Produk</a>
        </div>
    </div>

    <form class="toolbar" method="GET" action="{{ route('admin.produk.index') }}">
        <div class="grow">
            <input class="input-search" type="search" name="cari" value="{{ $cari }}" placeholder="Cari nama menu...">
        </div>
        <div class="field" style="min-width: 170px;">
            <select name="kategori">
                <option value="">Semua kategori</option>
                @foreach ($kategoriTersedia as $item)
                    <option value="{{ $item }}" @selected($kategori === $item)>{{ $item }}</option>
                @endforeach
            </select>
        </div>
        <div class="field" style="min-width: 210px;">
            <select name="penawaran_spesial">
                <option value="">Semua tampilan</option>
                <option value="1" @selected($penawaranSpesial === '1')>Box Penawaran Spesial ({{ $jumlahPenawaranSpesial }})</option>
                <option value="0" @selected($penawaranSpesial === '0')>Menu Reguler</option>
            </select>
        </div>
        <button class="btn btn-outline" type="submit">Terapkan</button>
        @if ($cari !== '' || $kategori !== '' || $penawaranSpesial !== '')
            <a class="btn btn-ghost" href="{{ route('admin.produk.index') }}">Reset</a>
        @endif
    </form>

    <section class="card">
        @if ($daftar->isEmpty())
            <div class="empty">
                <div class="empty-icon">@include('admin.partials.icon', ['nama' => 'utensils'])</div>
                <h3>Belum ada produk</h3>
                <p>Tambahkan menu baru agar muncul di katalog aplikasi Flutter.</p>
                <a class="btn btn-primary" href="{{ route('admin.produk.create') }}">Tambah Produk</a>
            </div>
        @else
            <div class="table-wrap">
                <table>
                    <thead>
                        <tr>
                            <th>Menu</th>
                            <th>Kategori</th>
                            <th>Harga</th>
                            <th>Stok</th>
                            <th>Status</th>
                            <th>Varian</th>
                            <th class="text-right">Aksi</th>
                        </tr>
                    </thead>
                    <tbody>
                        @foreach ($daftar as $produk)
                            @php
                                $statusProduk = ! $produk->tersedia
                                    ? ['Nonaktif', 'danger']
                                    : ($produk->stok <= 0 ? ['Habis', 'warning'] : ['Tersedia', 'success']);
                            @endphp
                            <tr>
                                <td>
                                    <div class="cell-main">
                                        {{ $produk->nama }}
                                        @if ($produk->penawaran_spesial)
                                            <span class="badge badge-primary" style="margin-left: 6px;">
                                                Penawaran Spesial
                                                @if ($produk->label_penawaran)
                                                    · {{ $produk->label_penawaran }}
                                                @elseif ($produk->diskon_persen)
                                                    · Diskon {{ $produk->diskon_persen }}%
                                                @endif
                                            </span>
                                        @endif
                                    </div>
                                    <div class="cell-sub">
                                        {{ $produk->bisa_pedas ? 'Bisa pedas' : 'Tidak pedas' }} ·
                                        persiapan {{ $produk->waktu_persiapan_menit }} menit
                                    </div>
                                </td>
                                <td>{{ $produk->kategori }}</td>
                                <td class="nowrap">{{ \App\Support\Uang::rupiah($produk->harga) }}</td>
                                <td>
                                    <form class="stock-form" method="POST" action="{{ route('admin.produk.stok', $produk) }}">
                                        @csrf
                                        @method('PATCH')
                                        <button class="stock-btn" type="submit" name="aksi" value="kurang" title="Kurangi stok">−</button>
                                        <input class="stock-input" type="number" name="stok" min="0" value="{{ $produk->stok }}" aria-label="Stok {{ $produk->nama }}">
                                        <button class="stock-btn" type="submit" name="aksi" value="tambah" title="Tambah stok">+</button>
                                        <button class="btn btn-sm btn-outline" type="submit" name="aksi" value="set">Set</button>
                                    </form>
                                </td>
                                <td>
                                    <div class="status-toggle">
                                        <span class="badge badge-{{ $statusProduk[1] }}">{{ $statusProduk[0] }}</span>
                                        <form class="inline-form" method="POST" action="{{ route('admin.produk.ketersediaan', $produk) }}">
                                            @csrf
                                            @method('PATCH')
                                            <input type="hidden" name="tersedia" value="{{ $produk->tersedia ? 0 : 1 }}">
                                            <button class="btn btn-sm {{ $produk->tersedia ? 'btn-danger' : 'btn-success' }}" type="submit">
                                                {{ $produk->tersedia ? 'Set Habis' : 'Set Tersedia' }}
                                            </button>
                                        </form>
                                    </div>
                                </td>
                                <td class="cell-sub">
                                    {{ $produk->varian->map(fn ($varian) => $varian->nama)->implode(', ') ?: '-' }}
                                </td>
                                <td class="text-right">
                                    <div class="actions" style="justify-content: flex-end;">
                                        <form class="inline-form" method="POST" action="{{ route('admin.produk.penawaran-spesial', $produk) }}">
                                            @csrf
                                            @method('PATCH')
                                            <input type="hidden" name="penawaran_spesial" value="{{ $produk->penawaran_spesial ? 0 : 1 }}">
                                            <button class="btn btn-sm {{ $produk->penawaran_spesial ? 'btn-ghost' : 'btn-success' }}" type="submit">
                                                {{ $produk->penawaran_spesial ? 'Tarik Spesial' : '+ Spesial' }}
                                            </button>
                                        </form>
                                        <a class="btn btn-sm btn-outline" href="{{ route('admin.produk.edit', $produk) }}">Ubah</a>
                                        <form class="inline-form" method="POST" action="{{ route('admin.produk.destroy', $produk) }}"
                                              data-konfirmasi="Hapus menu &quot;{{ $produk->nama }}&quot;? Tindakan ini tidak dapat dibatalkan.">
                                            @csrf
                                            @method('DELETE')
                                            <button class="btn btn-sm btn-danger" type="submit">Hapus</button>
                                        </form>
                                    </div>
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
