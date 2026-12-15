@extends('admin.layouts.guest')

@section('judul', 'Masuk Admin')

@section('konten')
    <div class="auth-panel">
        <div class="login-card">
            <div class="login-brand">
                <img src="{{ asset('images/makanyuk-app-icon.png') }}" alt="Logo MakanYuk!" width="56" height="56">
                <div>
                    <strong>MakanYuk!</strong>
                    <span class="muted small">Panel Admin</span>
                </div>
            </div>

            <h1>Masuk ke panel admin</h1>
            <p class="login-lead">Kelola pesanan, produk, promo, dan operasional toko dari satu tempat.</p>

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

            <form method="POST" action="{{ route('admin.login.proses') }}">
                @csrf

                <div class="field">
                    <label for="email">Email admin</label>
                    <input id="email" type="email" name="email" value="{{ old('email') }}" required autofocus autocomplete="username" placeholder="nama@makanyuk.id">
                </div>

                <div class="field">
                    <label for="password">Kata sandi</label>
                    <input id="password" type="password" name="password" required autocomplete="current-password" placeholder="Masukkan kata sandi">
                </div>

                <label class="check">
                    <input type="checkbox" name="ingat" value="1">
                    <span>Ingat saya di perangkat ini</span>
                </label>

                <button class="btn btn-primary btn-block" type="submit">Masuk</button>
            </form>

            <p class="login-foot">Akses khusus administrator MakanYuk!</p>
        </div>
    </div>
@endsection
