<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="color-scheme" content="light">
    <meta name="theme-color" content="#4e342e">
    <meta name="csrf-token" content="{{ csrf_token() }}">
    <title>@yield('judul', 'Dashboard') · MakanYuk! Admin</title>
    <link rel="icon" type="image/png" href="{{ asset('images/favicon.png') }}">
    <link rel="preload" href="{{ asset('fonts/Poppins-Regular.ttf') }}" as="font" type="font/ttf" crossorigin>
    <link rel="stylesheet" href="{{ asset('css/admin.css') }}?v=2">
</head>
<body class="panel">
    @php
        $menu = [
            [
                'label' => 'Ringkasan',
                'tautan' => [
                    ['rute' => 'admin.dashboard', 'pola' => 'admin.dashboard', 'ikon' => 'dashboard', 'teks' => 'Dashboard'],
                ],
            ],
            [
                'label' => 'Operasional',
                'tautan' => [
                    ['rute' => 'admin.pesanan.index', 'pola' => 'admin.pesanan.*', 'ikon' => 'receipt', 'teks' => 'Pesanan', 'badge' => $jumlahPerluKonfirmasi ?? 0],
                    ['rute' => 'admin.ulasan.index', 'pola' => 'admin.ulasan.*', 'ikon' => 'star', 'teks' => 'Ulasan & Pembatalan', 'badge' => $jumlahPermintaanBatal ?? 0],
                    ['rute' => 'admin.webhook.index', 'pola' => 'admin.webhook.*', 'ikon' => 'wallet', 'teks' => 'Log Webhook'],
                    ['rute' => 'admin.produk.index', 'pola' => 'admin.produk.*', 'ikon' => 'utensils', 'teks' => 'Kelola Produk'],
                    ['rute' => 'admin.promo.index', 'pola' => 'admin.promo.*', 'ikon' => 'ticket', 'teks' => 'Promo & Voucher'],
                    ['rute' => 'admin.support.index', 'pola' => 'admin.support.*', 'ikon' => 'chat', 'teks' => 'Pesan CS', 'badge' => $jumlahPesanBelumDibaca ?? 0],
                    ['rute' => 'admin.toko.index', 'pola' => 'admin.toko.*', 'ikon' => 'clock', 'teks' => 'Jam Kerja'],
                    ['rute' => 'admin.pengaturan', 'pola' => 'admin.pengaturan*', 'ikon' => 'settings', 'teks' => 'Pengaturan'],
                ],
            ],
            [
                'label' => 'Referensi',
                'tautan' => [
                    ['rute' => 'admin.referensi.index', 'pola' => 'admin.referensi.*', 'ikon' => 'book', 'teks' => 'Kurir & Pembayaran'],
                ],
            ],
        ];
    @endphp

    <div class="admin-shell">
        <aside class="sidebar">
            <a class="brand" href="{{ route('admin.dashboard') }}">
                <img class="brand-logo" src="{{ asset('images/makanyuk-app-icon.png') }}" alt="" width="40" height="40">
                <span class="brand-text">
                    <strong>MakanYuk!</strong>
                    <small>Panel Admin</small>
                </span>
            </a>

            <nav class="nav" aria-label="Navigasi utama">
                @foreach ($menu as $grup)
                    <span class="nav-section">{{ $grup['label'] }}</span>
                    @foreach ($grup['tautan'] as $tautan)
                        @php($aktif = request()->routeIs($tautan['pola']))
                        <a class="nav-link {{ $aktif ? 'active' : '' }}" href="{{ route($tautan['rute']) }}" @if ($aktif) aria-current="page" @endif>
                            @include('admin.partials.icon', ['nama' => $tautan['ikon'], 'kelas' => 'nav-ikon'])
                            <span>{{ $tautan['teks'] }}</span>
                            @if (($tautan['badge'] ?? 0) > 0)
                                <span class="nav-badge">{{ $tautan['badge'] }}</span>
                            @endif
                        </a>
                    @endforeach
                @endforeach
            </nav>

            <div class="sidebar-footer">
                <div class="user-chip">
                    <span class="avatar">{{ \Illuminate\Support\Str::upper(\Illuminate\Support\Str::substr(auth()->user()->name, 0, 1)) }}</span>
                    <div class="user-meta">
                        <strong>{{ auth()->user()->name }}</strong>
                        <small>{{ auth()->user()->email }}</small>
                    </div>
                </div>
                <form method="POST" action="{{ route('admin.logout') }}">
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
                <a class="topbar-brand" href="{{ route('admin.dashboard') }}">
                    <img src="{{ asset('images/makanyuk-app-icon.png') }}" alt="" width="28" height="28">
                    <strong>MakanYuk!</strong>
                </a>
                <div class="topbar-title">
                    <span class="crumb">Panel Admin</span>
                    <span class="crumb-sep">/</span>
                    <strong>@yield('judul', 'Dashboard')</strong>
                </div>
                <div class="topbar-actions">
                    <a class="topbar-link" href="{{ route('dokumentasi.api') }}">Dokumentasi API</a>
                    <form method="POST" action="{{ route('admin.logout') }}" class="topbar-logout">
                        @csrf
                        <button class="icon-btn" type="submit" aria-label="Keluar" title="Keluar">
                            @include('admin.partials.icon', ['nama' => 'logout'])
                        </button>
                    </form>
                </div>
            </header>

            <nav class="mobile-nav" aria-label="Navigasi utama">
                @foreach ($menu as $grup)
                    @foreach ($grup['tautan'] as $tautan)
                        @php($aktif = request()->routeIs($tautan['pola']))
                        <a class="mobile-link {{ $aktif ? 'active' : '' }}" href="{{ route($tautan['rute']) }}" @if ($aktif) aria-current="page" @endif>
                            @include('admin.partials.icon', ['nama' => $tautan['ikon'], 'kelas' => 'nav-ikon'])
                            <span>{{ $tautan['teks'] }}</span>
                            @if (($tautan['badge'] ?? 0) > 0)
                                <span class="nav-badge">{{ $tautan['badge'] }}</span>
                            @endif
                        </a>
                    @endforeach
                @endforeach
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
</body>
</html>
