@extends('kurir.layouts.guest')

@section('judul', 'Masuk Kurir')

@section('konten')
    <div class="auth-panel">
        <div class="login-card">
            <div class="login-brand">
                <img src="{{ asset('images/makanyuk-app-icon.png') }}" alt="Logo MakanYuk!" width="56" height="56">
                <div>
                    <strong>MakanYuk!</strong>
                    <span class="muted small">Portal Kurir</span>
                </div>
            </div>

            <h1>Masuk ke portal kurir</h1>
            <p class="login-lead">Lihat tugas pengantaran di wilayahmu, perbarui status, dan kirim posisi kurir ke pelanggan.</p>

            @if (isset($errors) && $errors->any())
                <div class="alert alert-danger">
                    <strong>Gagal masuk.</strong>
                    <ul>
                        @foreach ($errors->all() as $error)
                            <li>{{ $error }}</li>
                        @endforeach
                    </ul>
                </div>
            @endif

            @if (session('sukses'))
                <div class="alert alert-success">{{ session('sukses') }}</div>
            @endif

            <form method="POST" action="{{ route('kurir.login.proses') }}">
                @csrf

                <div class="field">
                    <label for="email">Email kurir</label>
                    <input id="email" type="email" name="email" value="{{ old('email') }}" required autofocus autocomplete="username" placeholder="kurir@makanyuk.id">
                </div>

                <div class="field">
                    <label for="password">Kata sandi</label>
                    <input id="password" type="password" name="password" required autocomplete="current-password" placeholder="Masukkan kata sandi">
                </div>

                <label class="check">
                    <input type="checkbox" name="ingat" value="1">
                    <span>Ingat saya di perangkat ini</span>
                </label>

                <button class="btn btn-primary btn-block" type="submit">Masuk Portal Kurir</button>
            </form>

            <p class="login-foot">Khusus petugas kurir aktif MakanYuk!.</p>
        </div>
    </div>
@endsection
