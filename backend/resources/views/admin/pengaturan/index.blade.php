@extends('admin.layouts.app')

@section('judul', 'Pengaturan')

@section('konten')
    <div class="page-head">
        <div>
            <h1>Pengaturan Admin</h1>
            <p>Kelola akun admin dan pantau konfigurasi server yang dipakai aplikasi.</p>
        </div>
        <a class="btn btn-outline" href="{{ route('admin.dashboard') }}">Kembali ke Dashboard</a>
    </div>

    <div class="grid two-col">
        <div class="stack">
            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Profil Admin</h2>
                        <p class="card-sub">Nama dan email untuk masuk ke panel.</p>
                    </div>
                </div>

                <form method="POST" action="{{ route('admin.pengaturan.akun') }}">
                    @csrf
                    @method('PUT')

                    <div class="form-grid">
                        <div class="field full @error('name') has-error @enderror">
                            <label for="name">Nama admin</label>
                            <input id="name" type="text" name="name" value="{{ old('name', $admin->name) }}" maxlength="100" required>
                            @error('name') <span class="error">{{ $message }}</span> @enderror
                        </div>

                        <div class="field full @error('email') has-error @enderror">
                            <label for="email">Email</label>
                            <input id="email" type="email" name="email" value="{{ old('email', $admin->email) }}" maxlength="150" required>
                            @error('email') <span class="error">{{ $message }}</span> @enderror
                        </div>
                    </div>

                    <div class="form-actions">
                        <button class="btn btn-primary" type="submit">Simpan Profil</button>
                    </div>
                </form>
            </section>

            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Ganti Kata Sandi</h2>
                        <p class="card-sub">Minimal 8 karakter. Sesi admin akan diperbarui setelah berhasil.</p>
                    </div>
                </div>

                <form method="POST" action="{{ route('admin.pengaturan.sandi') }}">
                    @csrf
                    @method('PUT')

                    <div class="form-grid">
                        <div class="field full @error('password_lama') has-error @enderror">
                            <label for="password_lama">Kata sandi sekarang</label>
                            <input id="password_lama" type="password" name="password_lama" autocomplete="current-password" required>
                            @error('password_lama') <span class="error">{{ $message }}</span> @enderror
                        </div>

                        <div class="field @error('password') has-error @enderror">
                            <label for="password">Kata sandi baru</label>
                            <input id="password" type="password" name="password" autocomplete="new-password" required>
                            @error('password') <span class="error">{{ $message }}</span> @enderror
                        </div>

                        <div class="field">
                            <label for="password_confirmation">Ulangi kata sandi baru</label>
                            <input id="password_confirmation" type="password" name="password_confirmation" autocomplete="new-password" required>
                        </div>
                    </div>

                    <div class="form-actions">
                        <button class="btn btn-primary" type="submit">Perbarui Kata Sandi</button>
                    </div>
                </form>
            </section>
        </div>

        <div class="stack">
            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Status Sistem</h2>
                        <p class="card-sub">Nilai dari konfigurasi server saat ini.</p>
                    </div>
                </div>

                <div class="info-list">
                    @foreach ($sistem as $item)
                        <div class="info-row">
                            <span>{{ $item['label'] }}</span>
                            <span class="badge badge-{{ $item['nada'] }}" style="max-width: 62%; text-align: right; word-break: break-word;">
                                {{ $item['nilai'] }}
                            </span>
                        </div>
                    @endforeach
                </div>
            </section>

            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Push Notification</h2>
                        <p class="card-sub">Dikirim ke aplikasi saat status pesanan berubah.</p>
                    </div>
                </div>

                <div class="alert alert-info" style="margin-bottom: 0;">
                    <strong>Konfigurasi FCM</strong>
                    Isi <code>FIREBASE_PROJECT_ID</code> dan <code>FIREBASE_CREDENTIALS</code> di
                    berkas <code>.env</code>, lalu jalankan queue worker
                    <code>php artisan queue:work</code>. Tanpa itu, notifikasi lonceng tetap
                    tersimpan di aplikasi tetapi push tidak terkirim.
                </div>
            </section>

            <section class="card">
                <div class="card-header">
                    <div>
                        <h2 class="card-title">Akun Darurat</h2>
                        <p class="card-sub">Bila lupa kata sandi, buat ulang dari terminal server.</p>
                    </div>
                </div>
                <p class="muted small" style="margin-bottom: 10px;">Perintah berikut memperbarui atau membuat akun admin baru:</p>
                <pre style="margin: 0; padding: 12px; overflow-x: auto; border-radius: 10px; background: #2a1b10; color: #fbe9d7; font-size: 12px;">php artisan admin:buat --email=admin@domain.com --name="Admin"</pre>
            </section>
        </div>
    </div>
@endsection
