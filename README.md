# MakanYuk! — Aplikasi Pemesanan Makanan & Minuman Siap Saji

**MakanYuk!** (`v1.0.2+3`) adalah proyek tugas UTS & UAS mata kuliah **Pemrograman Aplikasi Perangkat Bergerak (PAPB)** dan **Sistem Terdistribusi (SISTER)** oleh Kelompok 1, Program Studi S1 Informatika, Institut Teknologi Sains dan Kesehatan dr. Soepraoen Malang.

Aplikasi terdiri atas **REST API & Panel Admin (Laravel 12)** di `backend/`, **aplikasi mobile pelanggan (Flutter)** di `mobile/`, konfigurasi infrastruktur terdistribusi di `deploy/`, uji beban di `loadtest/`, serta dokumentasi & PRD di `docs/`.

---

## Tautan Produksi & Aset

| Aset | Alamat |
|---|---|
| Aplikasi Web & Proxy | `https://artandyo.cloud` |
| Panel Admin | `https://artandyo.cloud/admin` |
| Dokumentasi API (Swagger UI) | `https://artandyo.cloud/api-docs` |
| Spesifikasi OpenAPI 3.0 | `https://artandyo.cloud/api/openapi.json` |
| Health Check | `https://artandyo.cloud/up` |
| Rilis APK Android (`v1.0.2`) | `https://github.com/bagus-26/ProjectUTS-PAPB/releases` |
| Koleksi Postman | [`docs/MakanYuk.postman_collection.json`](docs/MakanYuk.postman_collection.json) |
| PRD & Kontrak API | [`docs/PRD.md`](docs/PRD.md) · [`docs/kontrak-api-v1.md`](docs/kontrak-api-v1.md) |

---

## Identitas Kelompok

| Kode | Nama | NIM | Peran |
|---|---|---|---|
| PM | Bagus Artandyo Witjaksono | 24102029 | Project Manager, fondasi backend & Flutter, integrasi, server & CI/CD |
| A1 | Adhiyatma Pandu Hermansyah | 24102002 | Backend: basis data, seeder, Produk |
| A2 | Nurul Maghfiroh | 24102051 | Backend: Keranjang, Checkout, transaksi |
| A3 | Alifia Az-Zahrah Murtidewi | 24102004 | UI/UX Flutter |
| A4 | Erika Salsabila Intania | 24102009 | Flutter: Katalog, Rincian Produk, Favorit, Riwayat |
| A5 | Mir'atus Sani Fadillah | 24102047 | Flutter: Keranjang, Checkout, Rincian Pesanan, Widget |

---

## Fitur Utama

### Aplikasi Mobile (Pembeli — Flutter)
- **Onboarding 1x & Tema Otomatis**: Penanda `sudah_onboarding` (2 indikator halaman), tema terang/gelap mengikuti sistem dengan opsi manual.
- **Autentikasi Lengkap**: Registrasi, login username/email + password (lockout `429` setelah 5x gagal), Google Sign-In, lupa/reset password & verifikasi email/HP via OTP 6 digit.
- **Katalog, Favorit & Ulasan**: Filter kategori, pencarian, pagination (`?halaman=&per_halaman=`), varian porsi (`Reguler`/`Jumbo`/`Large`), tingkat kepedasan (`bisa_pedas`), catatan item, favorit tersinkron server, serta ulasan bintang dengan unggah foto & video.
- **Keranjang & Checkout Idempoten**: Validasi stok di server, wajib header `X-Kunci-Idempoten`, kode promo/voucher (reservasi atomik saat checkout), dan penolakan `409 toko_tutup` di luar jam operasional WIB dari panel admin.
- **Ongkir Berbasis Jarak & Rute Jalan**: Patokan kurir strategis (Area Kampus 0–5 km, Dalam Kota 0–15 km, Kabupaten/Luar Kota) dan polyline rute mengikuti jalan melalui `GET /api/rute` (OSRM dengan fallback garis lurus).
- **Pembayaran Xendit & Pelacakan**: Checkout membuat invoice Xendit (`QRIS`, `e-wallet`, `VA`, `kartu`), pelacakan posisi kurir berbasis peta (`flutter_map`), konfirmasi pesanan diterima, dan notifikasi push **Firebase Cloud Messaging (FCM)** langsung di OS Android.

### Backend API & Panel Admin (Laravel 12)
- **Stateless JWT (HS256)** lintas server dengan `token_expires_at` 30 hari dan pencabutan sesi via hash SHA-256.
- **Panel Admin (`/admin`)**: Dasbor grafik penjualan 7/30 hari, peringatan stok menipis, ekspor laporan CSV & siap cetak/PDF, CRUD produk & penawaran spesial, pengelolaan jam operasional (`GET /api/toko`), ulasan pembatalan, audit trail riwayat status pesanan, serta **Log Webhook Pembayaran**.
- **Keamanan & Ketahanan**: Middleware otorisasi admin (`admin`), pembatasan transisi status pesanan pelanggan, verifikasi `x-callback-token` + nominal + invoice ID pada webhook Xendit, throttling endpoint sensitif, `lockForUpdate()` dalam transaksi database, dan dukungan HTTP `Range` (`206 Partial Content`) pada streaming video ulasan.

---

## Arsitektur Produksi (3 VPS)

| Node | IP | Peran |
|---|---|---|
| **Server 1** | `202.10.41.65` | Nginx Reverse Proxy & Load Balancer (round robin, SSL `artandyo.cloud`), Redis |
| **Server 2** | `202.10.42.67` | Laravel 12 (`server-2`), Queue Worker (`makanyuk-queue.service`), MySQL 8.4 Primary |
| **Server 3** | `202.10.42.48` | Laravel 12 (`server-3`), Queue Worker (`makanyuk-queue.service`), MySQL 8.4 Replica |

---

## Aturan Bisnis Sesuai PRD

1. **Varian & Kepedasan**: Harga akhir dihitung di server dari harga produk + tambahan harga varian (`varian_produk`). Tingkat kepedasan (`tidak_pedas`, `sedang`, `pedas`, `sangat_pedas`) hanya berlaku bila `bisa_pedas = true`.
2. **Jam Operasional Toko**: Jam buka/tutup diambil dari tabel `toko` (`GET /api/toko`). Checkout di luar jam operasional WIB atau saat tutup manual ditolak server dengan `409 toko_tutup`.
3. **Kurir Kampus**: Opsi *Kurir Toko — Area Kampus* otomatis dinonaktifkan ketika jarak tujuan melebihi radius 5 km dari patokan Sukun / luar kota.
4. **Pembayaran & Webhook**: Invoice Xendit diproses lewat `POST /api/xendit/callback` (alias `POST /api/webhooks/payment`). Server memvalidasi `x-callback-token`, `invoice_id`, `external_id`, dan kesesuaian nominal sebelum mengubah status menjadi `dibayar`.
5. **Ulasan & Voucher**: Ulasan yang menyertakan `pesanan_id` diverifikasi kepemilikan, status `selesai`, dan keberadaan produk. Voucher direservasi (`reserved`) saat checkout, menjadi `used` saat pesanan `selesai`, dan dilepas kembali bila dibatalkan.

---

## Menjalankan Secara Lokal

### 1. Backend (Laravel 12)
Prasyarat: **PHP 8.3+**, **Composer**, **MySQL 8**, dan ekstensi `pdo_mysql`.

```bash
cd backend
composer install
copy .env.example .env
php artisan key:generate
```

Buat database `fastfooduts` di MySQL, sesuaikan kredensial `DB_*` serta `JWT_SECRET` di `backend/.env`, lalu jalankan:

```bash
php artisan migrate --seed
php artisan serve --host=0.0.0.0 --port=8000
```

Panel admin lokal tersedia di `http://127.0.0.1:8000/admin` dan Swagger UI di `http://127.0.0.1:8000/api-docs`.

**Akun uji bawaan seeder:**
- **Admin (`/admin`)**: `admin@makanyuk.test` / `admin12345`
- **Pembeli (Mobile/API)**: daftar langsung melalui aplikasi atau `POST /api/auth/register`, atau masuk dengan Google Sign-In.

> Panduan integrasi Xendit tersedia di [`docs/integrasi-xendit.md`](docs/integrasi-xendit.md). Jangan pernah menyimpan secret nyata di `backend/.env.example`.

### 2. Mobile (Flutter)
```bash
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://<IPv4-laptop>:8000/api
```

Untuk terhubung langsung ke server produksi:
```bash
flutter run --dart-define=API_BASE_URL=https://artandyo.cloud/api
```

Untuk membangun APK rilis:
```bash
flutter build apk --release --dart-define=API_BASE_URL=https://artandyo.cloud/api
```

### 3. Docker 3-Node (Opsional)
```bash
docker compose up -d --build
```
Menjalankan Load Balancer Nginx (`:8080`), `app-server-2`, `app-server-3`, `db-primary` (MySQL 8), dan `redis`.

---

## Ringkasan Endpoint API

Seluruh respons memakai pembungkus standar: `status`, `code` (string), `message`, `data`, dan `errors` (khusus `422`). Dokumentasi lengkap tersedia di `https://artandyo.cloud/api-docs`.

| Grup | Endpoint |
|---|---|
| **Auth** | `POST /api/auth/register`, `POST /api/auth/login`, `POST /api/auth/google`, `POST /api/auth/forgot-password`, `POST /api/auth/reset-password`, `POST /api/auth/verify/request`, `POST /api/auth/verify/confirm`, `GET /api/auth/me`, `POST /api/auth/logout` |
| **Produk & Toko** | `GET /api/produk`, `GET /api/produk/{id}`, `GET/POST /api/produk/{id}/ulasan`, `GET /api/kategori`, `GET /api/toko`, `GET /api/rute`, `GET /api/kurir` |
| **Admin API** | `GET /api/admin/menus`, `PATCH /api/admin/menus/{id}/stock`, `POST /api/produk`, `PUT /api/produk/{id}`, `DELETE /api/produk/{id}` *(khusus role admin)* |
| **Keranjang & Pesanan** | `GET/POST /api/keranjang`, `PUT/DELETE /api/keranjang/{id}`, `POST /api/checkout`, `GET /api/pesanan`, `GET /api/pesanan/{id}`, `GET /api/pesanan/{id}/tracking`, `PATCH /api/pesanan/{id}/status` |
| **Favorit & Promo** | `GET /api/favorit`, `POST/DELETE /api/favorit/{produkId}`, `GET /api/promo`, `POST /api/promo/redeem` |
| **Pembayaran** | `GET /api/metode-pembayaran`, `POST /api/pesanan/{id}/pembayaran`, `POST /api/xendit/callback`, `POST /api/webhooks/payment` |
| **Profil & Notifikasi** | `GET/PATCH /api/profil`, `GET/POST /api/notifications`, `GET/POST /api/support/messages`, `POST/DELETE /api/device-tokens` |

---

## Pengujian & CI/CD

```bash
# Backend
cd backend
./vendor/bin/pint --test
./vendor/bin/phpunit

# Mobile
cd mobile
flutter analyze
flutter test

# Load Test (100 VU)
k6 run -e BASE_URL=https://artandyo.cloud -e JWT_TOKEN=<token> loadtest/stress_100vu.js
```

Workflow GitHub Actions (`.github/workflows/ci.yml`) otomatis menjalankan **Laravel Pint**, **PHPUnit**, **Flutter Analyze & Test**, build **APK release**, deploy ke **VPS 2, VPS 3, dan LB VPS 1**, serta smoke test ke `https://artandyo.cloud/up`.

---

## Struktur Repositori

```text
.
├── .github/workflows/     # CI/CD GitHub Actions (test, build APK, deploy VPS)
├── backend/               # REST API, Panel Admin, Migrasi, Seeder & Test (Laravel 12)
├── deploy/                # Konfigurasi Nginx LB, MySQL Replication, Redis & skrip VPS
├── docs/                  # PRD, kontrak API, Postman collection, PDF & panduan demo
├── loadtest/              # Skrip & laporan pengujian beban 100 VU (k6 & Python)
├── mobile/                # Aplikasi Flutter Android/iOS (v1.0.2+3)
├── AUDIT_REPORT_UAS.md    # Laporan audit kepatuhan UAS
├── docker-compose.yml     # Stack 3-node lokal (LB, 2 app server, MySQL, Redis)
└── README.md
```

---

## Pernyataan Pemakaian AI

Dalam pengembangan proyek UTS & UAS ini, tim menggunakan asisten AI (*opencode* / *Antigravity*) untuk membantu perancangan kode awal, penguatan keamanan (JWT, OTP, webhook, otorisasi), konfigurasi infrastruktur & CI/CD, skrip pengujian beban, serta dokumentasi. Seluruh kode, arsitektur, dan alur bisnis telah ditinjau, diuji, dan diverifikasi oleh tim.
