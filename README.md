# Toko Online Kelompok 1 — Makanan dan Minuman Siap Saji (MakanYuk!)

Repositori tugas UAS mata kuliah Pemrograman Aplikasi Perangkat Bergerak (PAPB) dan Sistem Terdistribusi. Sesuai PRD Bagian 12.1, proyek terdiri atas REST API Laravel + MySQL di `backend/`, aplikasi Flutter di `mobile/`, dokumentasi di `docs/`, dan README ini.



## 1. Identitas Kelompok

| Kode | Nama | NIM | Peran |
|---|---|---|---|
| PM | Bagus Artandyo Witjaksono | 24102029 | Project Manager (Ketua Kelompok), fondasi backend & Flutter, integrasi, README |
| A1 | Adhiyatma Pandu Hermansyah | 24102002 | Backend: basis data, seeder, Produk |
| A2 | Nurul Maghfiroh | 24102051 | Backend: Keranjang, Checkout, transaksi |
| A3 | Alifia Az-Zahrah Murtidewi | 24102004 | UI/UX Flutter |
| A4 | Erika Salsabila Intania | 24102009 | Flutter: Katalog, Rincian Produk, Kelola Produk, Riwayat |
| A5 | Mir'atus Sani Fadillah | 24102047 | Flutter: Keranjang, Checkout, Rincian Pesanan, Widget |

## 2. Domain dan Aturan Khas

Domain: makanan dan minuman siap saji. Atribut khas yang wajib ada:

- Varian porsi (`varian_produk`: Reguler/Jumbo/Large dengan tambahan harga).
- Tingkat kepedasan per item (`tidak_pedas`, `sedang`, `pedas`, `sangat_pedas`) hanya untuk produk `bisa_pedas = true`.
- Catatan per item (maksimal 200 karakter).
- Jam buka toko pada tabel `toko`.

Aturan bisnis: **checkout ditolak server dengan 409 `toko_tutup` bila waktu WIB di luar `jam_buka`–`jam_tutup`.** Flutter tidak boleh mematikan tombol checkout berdasarkan jam.

## 3. Menjalankan Backend

Prasyarat: PHP 8.3+, Composer, MySQL 8 (Laragon), dan ekstensi `pdo_mysql`.

```bash
cd backend
composer install
copy .env.example .env
php artisan key:generate
```

Buat basis data di MySQL (Laragon) bila belum ada:

```sql
CREATE DATABASE fastfooduts CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

Sesuaikan `DB_HOST`, `DB_PORT`, `DB_DATABASE`, `DB_USERNAME`, dan `DB_PASSWORD` pada `.env`. Default proyek: MySQL Laragon, `root`, tanpa kata sandi, basis data `fastfooduts`.

Migrasi dan seeder domain (produk, varian, kurir, metode pembayaran, toko, pelanggan, dan pesanan contoh) sudah tersedia dan dijalankan sekali:

```bash
php artisan migrate --seed
php artisan serve --host=0.0.0.0 --port=8000
```

Alamat lokal: `http://127.0.0.1:8000`. Zona waktu aplikasi: `Asia/Jakarta`.

## 4. Menjalankan Flutter

Jalankan Flutter dari direktori `mobile/`:

```bash
cd mobile
flutter pub get
flutter run
```

Untuk langkah lengkap menjalankan aplikasi di HP Android fisik melalui USB dan Wi-Fi pada Windows, lihat [mobile/PANDUAN-RUN-HP.md](mobile/PANDUAN-RUN-HP.md). Alamat backend dapat diatur saat menjalankan Flutter dengan `--dart-define=API_BASE_URL=http://<IPv4-laptop>:8000/api`; gunakan alamat IPv4 laptop yang menjalankan backend, bukan `localhost`. Backend harus listen pada semua interface:

```bash
php artisan serve --host=0.0.0.0 --port=8000
```

Untuk MuMu Player, sambungkan perangkat lewat ADB, jalankan `adb reverse tcp:8000 tcp:8000`, lalu gunakan alamat loopback saat menjalankan Flutter:

```bash
flutter run -d <id-perangkat> --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

PRD mensyaratkan izin `INTERNET` dan `android:usesCleartextTraffic="true"` pada manifest Android utama agar koneksi HTTP lokal dapat digunakan. Pastikan konfigurasi ini ada di `mobile/android/app/src/main/AndroidManifest.xml`.

Fitur alamat meminta lokasi hanya setelah pengguna menekan tombol lokasi. Aplikasi menggunakan koordinat perangkat untuk membantu mengisi alamat; lengkapi nama jalan dan patokan secara manual. Lokasi tidak dikirim ke layanan geocoding pihak ketiga. Profil, keranjang, dan riwayat pesanan mengikuti akun Google yang sedang login.

## 5. Autentikasi Pelanggan (JWT HS256, Email/Password, Google, & OTP)

Aplikasi Flutter mendukung login & registrasi dengan **Username/Email + Password**, **Google Sign-In**, pemulihan **Lupa Password / Reset Password (OTP 6 digit)**, serta **verifikasi Email OTP** (menggunakan `PengelolaAuth` / `AuthProvider` dan `PengelolaKeranjang` / `CartProvider` berbasis package `Provider`). Server menerbitkan token **Stateless JWT (HS256)** lintas server (menggunakan `JWT_SECRET` identik di Server 2 dan Server 3) dengan masa berlaku 30 hari (`token_expires_at`), hash SHA-256 tersimpan untuk pencabutan/logout, dan penguncian akun sementara (`429`) setelah 5 percobaan login gagal berturut-turut.

Akun uji standar setelah `php artisan db:seed`:
- **Admin (Web Panel `/admin`):** `admin@makanyuk.test` / `admin12345` (atau akun admin yang diatur saat deploy produksi).
- **Pembeli (Mobile App & REST API):** daftar akun baru lewat `POST /api/auth/register` / halaman **Daftar Akun** di aplikasi, atau gunakan akun Google Sign-In.

1. Buat **OAuth Client ID tipe Web application** di Google Cloud Console dan aktifkan OAuth consent screen.
2. Isi `backend/.env` dengan `GOOGLE_CLIENT_ID=<client-id-web>.apps.googleusercontent.com`, lalu jalankan `php artisan migrate --force`. Untuk menyegarkan token demo: `php artisan db:seed --class="Database\Seeders\PelangganSeeder" --force`.
3. Buat **OAuth Client ID tipe Android** dengan package `com.kelompok1.makanyuk` dan SHA-1 debug / release keystore (`mobile/android/key.properties.example`).
4. Jalankan Flutter dengan client ID web yang sama:
   `flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=<client-id-web> --dart-define=API_BASE_URL=https://artandyo.cloud/api`

Untuk iOS, tambahkan OAuth Client ID tipe iOS, jalankan dengan `--dart-define=GOOGLE_IOS_CLIENT_ID=<client-id-ios>`, dan daftarkan reversed client ID sebagai URL scheme di `ios/Runner/Info.plist`.

Token demo dari seeder (`token_expires_at = null`) tetap berlaku untuk Swagger dan pengujian backend:

| Pelanggan | Token |
|---|---|
| Pelanggan Uji 1 | diatur per deploy (`.env` / seeder, tidak dipublikasikan) |
| Pelanggan Uji 2 | diatur per deploy (`.env` / seeder, tidak dipublikasikan) |

Token salah, dicabut, atau kedaluwarsa dibalas `401` dengan pembungkus yang sama. Perilaku autentikasi dicakup `GoogleAuthTest`, `PasswordAuthTest`, dan `AuthSecurityTest`.

## 6. Daftar Endpoint

Daftar berikut adalah kontrak dalam PRD Bagian 6; endpoint yang terdaftar sudah diimplementasikan. Pembungkus respons: `status`, `code` (string), `message`, `data`, dan `errors` (khusus 422).

| Metode | Jalur | Fungsi | PIC |
|---|---|---|---|
| POST | `/api/auth/register` | Registrasi pelanggan baru | PM |
| POST | `/api/auth/login` | Login username/email + password (lockout 5x gagal) | PM |
| POST | `/api/auth/google` | Login Google (tanpa token) | PM |
| POST | `/api/auth/forgot-password` | Minta OTP 6 digit reset password | PM |
| POST | `/api/auth/reset-password` | Konfirmasi OTP dan ganti password | PM |
| POST | `/api/auth/verify/request` | Minta OTP verifikasi email / HP | PM |
| POST | `/api/auth/verify/confirm` | Konfirmasi OTP verifikasi email / HP | PM |
| GET | `/api/auth/me` | Profil akun yang sedang login | PM |
| POST | `/api/auth/logout` | Cabut token sesi | PM |
| GET | `/api/produk` | Daftar produk (`?kategori=`, `?cari=`, `?halaman=`, `?per_halaman=`) | A1 |
| GET | `/api/produk/{id}` | Rincian produk + varian + rating rata-rata | A1 |
| GET | `/api/produk/{id}/ulasan` | Rating rata-rata dan ulasan menu | A1 |
| POST | `/api/produk/{id}/ulasan` | Kirim rating & ulasan menu | A1 |
| POST | `/api/produk` | Tambah produk | A1 |
| PUT | `/api/produk/{id}` | Ubah produk | A1 |
| DELETE | `/api/produk/{id}` | Soft delete produk | A1 |
| GET | `/api/keranjang` | Isi keranjang + ringkasan (`?kurir_id=`) | A2 |
| POST | `/api/keranjang` | Tambah item keranjang | A2 |
| PUT | `/api/keranjang/{id}` | Ubah jumlah item | A2 |
| DELETE | `/api/keranjang/{id}` | Hapus item keranjang | A2 |
| GET | `/api/favorit` | Daftar menu favorit tersinkron server | A4 |
| POST | `/api/favorit/{produkId}` | Tambah menu ke favorit | A4 |
| DELETE | `/api/favorit/{produkId}` | Hapus menu dari favorit | A4 |
| GET | `/api/kurir` | Daftar kurir dan tarif | A3 |
| POST | `/api/checkout` | Buat pesanan (wajib `X-Kunci-Idempoten`) | A2 |
| GET | `/api/pesanan` | Riwayat pesanan (`?halaman=`, `?per_halaman=`) | A3 |
| GET | `/api/pesanan/{id}` | Rincian pesanan | A3 |
| GET | `/api/pesanan/{id}/tracking` | Posisi kurir, kontak, dan ETA pengiriman | A3 |
| PATCH | `/api/pesanan/{id}/status` | Ubah status / batalkan pesanan | A3 |
| GET | `/api/kategori` | Daftar kategori untuk filter | A1 |
| GET | `/api/metode-pembayaran` | Daftar metode pembayaran Xendit | A3 |
| POST | `/api/pesanan/{id}/pembayaran` | Siapkan tautan pembayaran Xendit | PM |
| POST | `/api/xendit/callback` | Webhook invoice Xendit (`x-callback-token` -> `dibayar` + Log Webhook) | PM |
| POST | `/api/webhooks/payment` | Alias webhook pembayaran Xendit | PM |
| GET/PATCH | `/api/profil` | Profil pelanggan, poin, status verifikasi | PM |
| GET/POST | `/api/support/messages` | Pesan pusat bantuan pelanggan | PM |
| GET/POST | `/api/notifications` | Notifikasi lonceng + mark-read | PM |

### Pembayaran Xendit

Metode `xendit_qris`, `xendit_ewallet`, `xendit_va`, dan `xendit_kartu` membuat invoice di Xendit saat checkout. Respons checkout menyertakan `pembayaran.invoice_url`; tombol **Bayar Sekarang** pada Rincian Pesanan membuka halaman tersebut. Status pesanan diperbarui oleh webhook `POST /api/xendit/callback` atau, sebagai cadangan, dengan menanyakan status invoice saat rincian pesanan dibuka. Panduan pendaftaran akun, pengisian kunci, dan pengujian tersedia di [`docs/integrasi-xendit.md`](docs/integrasi-xendit.md).

Dokumentasi endpoint API dalam format PDF tersedia di [`docs/PAPB-UTS_Kelompok-01_Makanan.pdf`](docs/PAPB-UTS_Kelompok-01_Makanan.pdf) (10 halaman: ERD, tabel endpoint, contoh request/response nyata, perhitungan, aturan bisnis, idempotensi, dan transisi status).

### Dokumentasi API (Swagger UI & Postman)

Dokumentasi interaktif tersedia lewat Swagger UI di `https://artandyo.cloud/api` dan `https://artandyo.cloud/api-docs` (lokal `http://127.0.0.1:8000/api-docs`), serta koleksi Postman v2.1 di [`docs/MakanYuk.postman_collection.json`](docs/MakanYuk.postman_collection.json).

1. Jalankan backend lokal (`cd backend && php artisan serve`) atau akses `https://artandyo.cloud/api-docs`.
2. Klik **Authorize**, isi token JWT pelanggan tanpa awalan `Bearer`, lalu gunakan **Try it out** pada endpoint yang ingin dicoba.
3. Spesifikasi OpenAPI 3.0 dapat diakses di `https://artandyo.cloud/api/openapi.json` (sumber: `backend/resources/openapi/openapi.json`).

### Panel Admin

Panel admin berbasis sesi tersedia di `https://artandyo.cloud/admin` (lokal: `http://127.0.0.1:8000/admin`). Panel ini memakai `StatusPesanan`, `PesananService`, `AturanProduk`, dan `ProdukService` yang sama dengan API.

- Login/logout admin dengan middleware `PastikanAdmin`.
- Dasbor grafik penjualan 7/30 hari, ekspor laporan CSV (`/admin/pesanan/ekspor/csv`) & laporan siap cetak/PDF (`/admin/pesanan/ekspor/laporan`).
- Manajemen pesanan lengkap: daftar pesanan beserta **Riwayat Perubahan Status (Audit Trail + timestamp)**, pemrosesan pengiriman, pembaruan lokasi/kontak/ETA kurir (`PATCH /admin/pesanan/{pesanan}/tracking`), dan **Log Notifikasi Webhook Pembayaran** (`/admin/webhook-logs`).
- CRUD produk (termasuk foto & Box Penawaran Spesial) dan pengaturan jam buka/tutup toko termasuk tutup manual sementara.

### Kontainerisasi Docker & Uji Beban (100 Pengguna Simultan)

- **Docker 3-Node Stack (`docker-compose.yml`):** menjalankan kontainer `lb` (Nginx Round Robin di port `8080`), `app-server-2` (`X-Server-ID: server-2`), `app-server-3` (`X-Server-ID: server-3`), `db-primary` (MySQL 8), dan `redis`:
  ```bash
  docker compose up -d --build
  ```
- **Stress Test 100 VU (`loadtest/`):**
  ```bash
  python loadtest/stress_100vu.py --base-url https://artandyo.cloud --vu 100
  # atau memakai k6:
  k6 run -e BASE_URL=https://artandyo.cloud -e JWT_TOKEN=<token> loadtest/stress_100vu.js
  ```
  Laporan hasil tersimpan di [`loadtest/HASIL_STRESS_TEST_100VU.md`](loadtest/HASIL_STRESS_TEST_100VU.md) dan [`AUDIT_REPORT_UAS.md`](AUDIT_REPORT_UAS.md).

Akses panel memerlukan `php artisan migrate --seed` agar `users.is_admin`, `toko.tutup_manual`, dan akun admin tersedia. Perilaku panel dicakup oleh `backend/tests/Feature/AdminPanelTest.php` (bagian dari `php artisan test`).

## 7. Simulasi Galat dan Jam Buka saat Demo

Gangguan hanya aktif bila `APP_ENV=local` (D-12). Tidak ada route tambahan.

- `SIMULASI_GALAT_500=true` membuat `GET /api/produk` membalas `500`.
- `SIMULASI_LAMBAT_DETIK=12` menunda respons agar batas waktu 10 detik di Flutter terpicu.
- Kembalikan kedua nilai ke `false` dan `0` setelah demo.

Mengubah jam buka lewat tinker (bukan mengubah jam laptop):

```bash
php artisan tinker --execute 'DB::table("toko")->update(["jam_buka" => "08:00", "jam_tutup" => "21:00"]);'
```

Lembar persiapan demo langsung (tanpa video): [`docs/lembar-demo-langsung.md`](docs/lembar-demo-langsung.md). Langkah demo baru dapat dijalankan setelah backend dan integrasi Flutter selesai.

## 8. Struktur Repositori

```text
.
|-- backend/                 # proyek Laravel 12 (REST API)
|   |-- database/migrations/
|   |-- database/seeders/
|   `-- .env.example
|-- mobile/                  # proyek Flutter
|   |-- lib/
|   |-- test/
|   `-- pubspec.yaml
|-- docs/                    # PRD, kontrak API, catatan Flutter, lembar demo, PDF dokumentasi API
|-- README.md
```

## 9. Alur Kerja

- `main` dilindungi: tanpa push langsung, PR wajib dengan minimal 1 approval dari pasangan review.
- Cabang: `be/<modul>-<ringkas>`, `fe/<halaman>-<ringkas>`, `docs/<ringkas>`, `fix/<ringkas>`.
- Format commit: `tipe(area): apa yang berubah`, contoh `feat(checkout): tolak pesanan di luar jam buka dengan 409`.
- Jangan memakai squash merge. Target minimal 6 commit bermakna per anggota pada minimal 4 hari berbeda.
- Ubah kontrak API hanya lewat PR ke `docs/PRD.md` yang disetujui pemilik endpoint dan pemakai Flutter.

## 10. Pernyataan Pemakaian AI dan Pustaka Pihak Ketiga

**Pernyataan Pemakaian AI:** Dalam pengerjaan proyek UTS & UAS ini, tim menggunakan asisten AI (*opencode* / *Antigravity*) untuk membantu merancang kerangka awal kode, implementasi autentikasi JWT, audit trail webhook/pesanan, konfigurasi infrastruktur Docker & Load Balancer, skrip stress test 100 VU, serta pengujian otomatis. Seluruh kode, konfigurasi server, dan alur bisnis telah ditinjau, diuji, dan diverifikasi oleh tim sehingga seluruh anggota memahami dan mampu menjelaskan arsitektur sistem secara utuh.

Pustaka produksi:

- Laravel 12 dan ekosistemnya (`laravel/framework`, `laravel/tinker`).
- Flutter dengan paket `dio` (permintaan HTTP), `provider` (manajemen state notifikasi & tema gelap/terang), `flutter_secure_storage` (penyimpanan token & penanda onboarding), `uuid` (kunci idempoten checkout), `geolocator` dan `flutter_map` (lokasi & pelacakan kurir), serta `url_launcher` (pembayaran Xendit & telepon kurir).

Pustaka pengembangan: PHPUnit, Laravel Pint, Laravel Pail, Laravel Boost. Payment gateway memakai Xendit Invoice API lewat HTTP client Laravel tanpa SDK tambahan. Operasional produksi berjalan pada 3 VPS (`artandyo.cloud`) dengan skrip backup & monitoring di `deploy/scripts/` (`backup-mysql.sh`, `check-uptime.sh`) serta rotasi log di `deploy/logrotate/makanyuk`.

## 11. Status Implementasi Saat Ini

- Backend (`backend/`) mengimplementasikan seluruh kontrak API v1 + autentikasi lengkap (register, login lockout, lupa/reset password OTP, verifikasi email/HP OTP, token TTL 30 hari), pagination (`?halaman=&per_halaman=`), favorit, ulasan/rating, pelacakan kurir, laporan CSV/PDF & grafik admin, serta integrasi Xendit.
- Aplikasi Flutter (`mobile/`) mengimplementasikan onboarding 1x (`sudah_onboarding`, 2 indikator titik), autentikasi penuh + lupa password + verifikasi OTP, katalog & semua menu berhalaman, favorit tersinkron server, ulasan produk, keranjang, checkout idempoten, pembayaran Xendit, pelacakan kurir berbasis peta (`flutter_map`), serta tema otomatis mengikuti tema sistem HP dengan pilihan manual terang/gelap (`PengelolaTema`).
- Pengujian terverifikasi lewat PHPUnit (`AuthSecurityTest`, `CheckoutCoreTest`, `ProdukPesananFiturTest`, `GoogleAuthTest`, `PasswordAuthTest`, `AdminPanelTest`, `XenditPembayaranTest`), `pint --test`, `flutter analyze`, dan `flutter test` (termasuk geocoding mock offline).
- Koleksi Postman tersedia di `docs/MakanYuk.postman_collection.json`, spesifikasi OpenAPI 3.0 di `backend/resources/openapi/openapi.json`, dan pipeline CI/CD (`.github/workflows/ci.yml`) mencakup pengujian backend + Pint, build artifact APK rilis Flutter, serta smoke test produksi ke `https://artandyo.cloud/up`.
