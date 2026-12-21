<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="color-scheme" content="light">
    <meta name="theme-color" content="#1f5d47">
    <meta name="csrf-token" content="{{ csrf_token() }}">
    <title>@yield('judul', 'Dashboard') · MakanYuk! Kurir</title>
    <link rel="icon" type="image/png" href="{{ asset('images/favicon.png') }}">
    <link rel="preload" href="{{ asset('fonts/Poppins-Regular.ttf') }}" as="font" type="font/ttf" crossorigin>
    <link rel="stylesheet" href="{{ asset('css/admin.css') }}?v=2">
    <style>
        .kurir-badge-zone { display: inline-flex; align-items: center; gap: 6px; padding: 4px 10px; border-radius: 999px; background: var(--green-soft); color: var(--green); font-size: 11.5px; font-weight: 600; }
        .kurir-order-list { display: flex; flex-direction: column; gap: 12px; }
        .kurir-order-card { display: flex; gap: 14px; justify-content: space-between; align-items: flex-start; flex-wrap: wrap; padding: 16px; border: 1px solid var(--line); border-radius: var(--radius); background: var(--surface-soft); }
        .kurir-order-card .alamat { color: var(--muted); font-size: 12px; margin-top: 3px; max-width: 420px; }
        .kurir-order-meta { display: flex; flex-direction: column; gap: 5px; min-width: 180px; }
        .kurir-order-meta .baris { display: flex; justify-content: space-between; gap: 12px; font-size: 12px; color: var(--muted); }
        .kurir-order-meta .baris strong { color: var(--ink); }
        .kurir-tracking-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
        @media (max-width: 720px) {
            .kurir-tracking-grid { grid-template-columns: 1fr; }
        }
    </style>
</head>
<body class="panel">
    <div class="admin-shell">
        <aside class="sidebar">
            <a class="brand" href="{{ route('kurir.dashboard') }}">
                <img class="brand-logo" src="{{ asset('images/makanyuk-app-icon.png') }}" alt="" width="40" height="40">
                <span class="brand-text">
                    <strong>MakanYuk!</strong>
                    <small>Portal Kurir</small>
                </span>
            </a>

            <nav class="nav" aria-label="Navigasi kurir">
                <span class="nav-section">Pengantaran</span>
                <a class="nav-link active" href="{{ route('kurir.dashboard') }}" aria-current="page">
                    @include('admin.partials.icon', ['nama' => 'package', 'kelas' => 'nav-ikon'])
                    <span>Pengantaran Saya</span>
                </a>
            </nav>

            <div class="sidebar-footer">
                <div class="user-chip">
                    <span class="avatar">{{ \Illuminate\Support\Str::upper(\Illuminate\Support\Str::substr(auth()->user()->name, 0, 1)) }}</span>
                    <div class="user-meta">
                        <strong>{{ auth()->user()->name }}</strong>
                        <small>{{ auth()->user()->kurirZona?->wilayah ?? auth()->user()->email }}</small>
                    </div>
                </div>
                <form method="POST" action="{{ route('kurir.logout') }}">
                    @csrf
                    <button class="btn btn-outline btn-block" type="submit">
                        @include('admin.partials.icon', ['nama' => 'logout'])
                        Keluar
                    </button>
                </form>
            </div>
        </aside>

        <div class="main">
            <header class="topbar">
                <a class="topbar-brand" href="{{ route('kurir.dashboard') }}">
                    <img src="{{ asset('images/makanyuk-app-icon.png') }}" alt="" width="28" height="28">
                    <strong>MakanYuk! Kurir</strong>
                </a>
                <div class="topbar-title">
                    <span class="crumb">Portal Kurir</span>
                    <span class="crumb-sep">/</span>
                    <strong>@yield('judul', 'Dashboard')</strong>
                </div>
                <div class="topbar-actions">
                    <span class="kurir-badge-zone">{{ auth()->user()->kurirZona?->nama ?? 'Semua Wilayah' }}</span>
                    <form method="POST" action="{{ route('kurir.logout') }}" class="topbar-logout">
                        @csrf
                        <button class="icon-btn" type="submit" aria-label="Keluar" title="Keluar">
                            @include('admin.partials.icon', ['nama' => 'logout'])
                        </button>
                    </form>
                </div>
            </header>

            <nav class="mobile-nav" aria-label="Navigasi kurir">
                <a class="mobile-link active" href="{{ route('kurir.dashboard') }}" aria-current="page">
                    @include('admin.partials.icon', ['nama' => 'package', 'kelas' => 'nav-ikon'])
                    <span>Pengantaran Saya</span>
                </a>
            </nav>

            <main class="content">
                @if (session('sukses'))
                    <div class="alert alert-success">{{ session('sukses') }}</div>
                @endif

                @if (session('galat'))
                    <div class="alert alert-danger">{{ session('galat') }}</div>
                @endif

                @if (isset($errors) && $errors->any())
                    <div class="alert alert-danger">
                        <strong>Periksa kembali data yang diisi.</strong>
                        <ul>
                            @foreach ($errors->all() as $error)
                                <li>{{ $error }}</li>
                            @endforeach
                        </ul>
                    </div>
                @endif

                @yield('konten')
            </main>
        </div>
    </div>

    <script src="{{ asset('js/admin.js') }}?v=2"></script>
    @stack('skrip')
</body>
</html>
