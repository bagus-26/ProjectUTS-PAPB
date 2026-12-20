@extends('admin.layouts.app')

@section('judul', $produk->exists ? 'Ubah Produk' : 'Tambah Produk')

@section('konten')
    @php
        $isUbah = $produk->exists;
        $pilihanKategori = collect($kategoriTersedia)
            ->push($produk->kategori)
            ->filter()
            ->unique()
            ->values();
    @endphp

    <div class="page-head">
        <div>
            <div class="actions" style="margin-bottom: 6px;">
                <a class="btn btn-sm btn-outline" href="{{ route('admin.produk.index') }}">← Kembali</a>
            </div>
            <h1>{{ $isUbah ? 'Ubah Produk' : 'Tambah Produk Baru' }}</h1>
            <p>{{ $isUbah ? 'Perubahan langsung terlihat di katalog & Box Penawaran Spesial Flutter.' : 'Lengkapi data menu sesuai kontrak API v1.' }}</p>
        </div>
    </div>

    <form method="POST"
          enctype="multipart/form-data"
          action="{{ $isUbah ? route('admin.produk.update', $produk) : route('admin.produk.store') }}">
        @csrf
        @if ($isUbah)
            @method('PUT')
        @endif

        <div class="grid form-split">
            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Informasi Menu</h2>
                        <p class="card-sub">Field yang sama dengan formulir produk di Flutter.</p>
                    </div>
                </div>

                <div class="form-grid">
                    <div class="field full @error('nama') has-error @enderror">
                        <label for="nama">Nama menu</label>
                        <input id="nama" type="text" name="nama" value="{{ old('nama', $produk->nama) }}" maxlength="150" required placeholder="Contoh: Nasi Goreng Spesial">
                        @error('nama') <span class="error">{{ $message }}</span> @enderror
                    </div>

                    <div class="field @error('harga') has-error @enderror">
                        <label for="harga">Harga (Rupiah)</label>
                        <input id="harga" type="number" name="harga" value="{{ old('harga', $produk->harga) }}" min="1" required placeholder="25000">
                        <span class="help">Angka tanpa titik atau koma.</span>
                        @error('harga') <span class="error">{{ $message }}</span> @enderror
                    </div>

                    <div class="field @error('kategori') has-error @enderror">
                        <label for="kategori">Kategori</label>
                        <select id="kategori" name="kategori" required>
                            @foreach ($pilihanKategori as $item)
                                <option value="{{ $item }}" @selected(old('kategori', $produk->kategori) === $item)>{{ $item }}</option>
                            @endforeach
                        </select>
                        @error('kategori') <span class="error">{{ $message }}</span> @enderror
                    </div>

                    <div class="field @error('stok') has-error @enderror">
                        <label for="stok">Stok</label>
                        <input id="stok" type="number" name="stok" value="{{ old('stok', $produk->stok ?? 10) }}" min="0" required>
                        @error('stok') <span class="error">{{ $message }}</span> @enderror
                    </div>

                    <div class="field @error('waktu_persiapan_menit') has-error @enderror">
                        <label for="waktu_persiapan_menit">Waktu persiapan (menit)</label>
                        <input id="waktu_persiapan_menit" type="number" name="waktu_persiapan_menit"
                               value="{{ old('waktu_persiapan_menit', $produk->waktu_persiapan_menit ?? 15) }}" min="0" required>
                        @error('waktu_persiapan_menit') <span class="error">{{ $message }}</span> @enderror
                    </div>

                    <div class="field full @error('deskripsi') has-error @enderror">
                        <label for="deskripsi">Deskripsi (opsional)</label>
                        <textarea id="deskripsi" name="deskripsi" placeholder="Ceritakan menu ini secara singkat">{{ old('deskripsi', $produk->deskripsi) }}</textarea>
                        @error('deskripsi') <span class="error">{{ $message }}</span> @enderror
                    </div>

                    <div class="field full @error('gambar') has-error @enderror">
                        <label for="gambar">Foto Menu (opsional)</label>
                        @if ($isUbah && $produk->gambar_url)
                            <div style="margin-bottom: 10px; display: flex; align-items: center; gap: 12px;">
                                <img src="{{ $produk->gambar_url }}" alt="{{ $produk->nama }}" style="width: 72px; height: 72px; object-fit: cover; border-radius: 12px; border: 1px solid #e5d8cc;">
                                <label class="check" style="margin: 0;">
                                    <input type="checkbox" name="hapus_gambar" value="1">
                                    <span>Hapus foto unggahan</span>
                                </label>
                            </div>
                        @endif
                        <input id="gambar" type="file" name="gambar" accept="image/png,image/jpeg,image/webp">
                        <span class="help">Format JPG/PNG/WebP maks. 2 MB. Jika kosong, aplikasi memakai foto aset bawaan.</span>
                        @error('gambar') <span class="error">{{ $message }}</span> @enderror
                    </div>
                </div>

                <div class="form-actions">
                    <a class="btn btn-outline" href="{{ route('admin.produk.index') }}">Batal</a>
                    <button class="btn btn-primary" type="submit">{{ $isUbah ? 'Simpan Perubahan' : 'Tambah Menu' }}</button>
                </div>
            </section>

            <div class="stack">
                <section class="card">
                    <div class="card-header">
                        <div>
                            <h2 class="card-title">Ketersediaan</h2>
                            <p class="card-sub">Kendali tampilan menu di aplikasi pembeli.</p>
                        </div>
                    </div>

                    <div class="check-group">
                        <input type="hidden" name="tersedia" value="0">
                        <label class="check">
                            <input type="checkbox" name="tersedia" value="1"
                                   @checked((bool) old('tersedia', $produk->exists ? $produk->tersedia : true))>
                            <span>
                                Tersedia untuk dipesan
                                <small>Menu disembunyikan dari pembeli bila dimatikan.</small>
                            </span>
                        </label>

                        <input type="hidden" name="bisa_pedas" value="0">
                        <label class="check">
                            <input type="checkbox" name="bisa_pedas" value="1"
                                   @checked((bool) old('bisa_pedas', $produk->bisa_pedas ?? false))>
                            <span>
                                Bisa pedas
                                <small>Pembeli dapat memilih tingkat kepedasan.</small>
                            </span>
                        </label>
                    </div>

                    @error('tersedia') <span class="error">{{ $message }}</span> @enderror
                    @error('bisa_pedas') <span class="error">{{ $message }}</span> @enderror
                </section>

                <section class="card">
                    <div class="card-header">
                        <div>
                            <h2 class="card-title">Box Penawaran Spesial (Pelanggan)</h2>
                            <p class="card-sub">Sinkron langsung dengan banner Penawaran Spesial di halaman Home pelanggan.</p>
                        </div>
                    </div>

                    <div class="stack">
                        <input type="hidden" name="penawaran_spesial" value="0">
                        <label class="check">
                            <input type="checkbox" name="penawaran_spesial" value="1"
                                   @checked((bool) old('penawaran_spesial', $produk->penawaran_spesial ?? false))>
                            <span>
                                Tampilkan di Box Penawaran Spesial
                                <small>Menu ini akan tampil di kartu Penawaran Spesial halaman utama aplikasi pelanggan.</small>
                            </span>
                        </label>

                        <div class="field @error('label_penawaran') has-error @enderror">
                            <label for="label_penawaran">Judul / Badge Banner (opsional)</label>
                            <input id="label_penawaran" type="text" name="label_penawaran"
                                   value="{{ old('label_penawaran', $produk->label_penawaran) }}"
                                   maxlength="60" placeholder="Contoh: DISKON 40% atau MENU BARU">
                            <span class="help">Kosongkan untuk menampilkan diskon % atau nama menu otomatis.</span>
                            @error('label_penawaran') <span class="error">{{ $message }}</span> @enderror
                        </div>

                        <div class="field @error('diskon_persen') has-error @enderror">
                            <label for="diskon_persen">Persentase Diskon (opsional)</label>
                            <input id="diskon_persen" type="number" name="diskon_persen"
                                   value="{{ old('diskon_persen', $produk->diskon_persen) }}"
                                   min="0" max="99" placeholder="Contoh: 40">
                            @error('diskon_persen') <span class="error">{{ $message }}</span> @enderror
                        </div>

                        <div class="field @error('teks_penawaran') has-error @enderror">
                            <label for="teks_penawaran">Subteks Penawaran (opsional)</label>
                            <input id="teks_penawaran" type="text" name="teks_penawaran"
                                   value="{{ old('teks_penawaran', $produk->teks_penawaran) }}"
                                   maxlength="140" placeholder="Contoh: Menu spesial baru hangat dari dapur">
                            @error('teks_penawaran') <span class="error">{{ $message }}</span> @enderror
                        </div>
                    </div>

                    @error('penawaran_spesial') <span class="error">{{ $message }}</span> @enderror
                </section>

                @if ($isUbah)
                    <section class="card">
                        <div class="card-header">
                            <div>
                                <h2 class="card-title">Varian Porsi</h2>
                                <p class="card-sub">Dikelola oleh seeder, ditampilkan seperti di Flutter.</p>
                            </div>
                        </div>

                        @if ($produk->varian->isEmpty())
                            <p class="muted small mb-0">Belum ada varian untuk menu ini.</p>
                        @else
                            <div class="info-list">
                                @foreach ($produk->varian as $varian)
                                    <div class="info-row">
                                        <span>
                                            {{ $varian->nama }}
                                            @if (! $varian->aktif)
                                                <span class="badge badge-neutral">Nonaktif</span>
                                            @endif
                                        </span>
                                        <strong>+{{ \App\Support\Uang::rupiah($varian->tambahan_harga) }}</strong>
                                    </div>
                                @endforeach
                            </div>
                        @endif
                    </section>
                @endif
            </div>
        </div>
    </form>
@endsection
