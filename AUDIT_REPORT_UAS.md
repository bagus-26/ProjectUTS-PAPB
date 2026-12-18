# AUDIT REPORT UAS — MakanYuk! (Kelompok 1)

- **Tanggal Audit:** 18 Desember 2026
- **Domain Produksi (Proxy Server 1):** `https://artandyo.cloud`
- **Web Admin:** `https://artandyo.cloud/admin`
- **Swagger UI & OpenAPI:** `https://artandyo.cloud/api-docs` & `https://artandyo.cloud/api/openapi.json`
- **Header Penanda Node:** `X-Server-ID` (`server-2` / `server-3`)

---

## 1. Ringkasan Eksekutif & Hasil Uji Otomatis Lokal

| Komponen Uji | Perintah Verifikasi | Hasil |
|---|---|---|
| **Gaya Kode Backend** | `.\vendor\bin\pint --test` | **PASS** |
| **Test Suite Backend (PHPUnit)** | `.\vendor\bin\phpunit --testdox` | **PASS — 42 tests, 270 assertions** (termasuk `UasComplianceTest`, `AuthSecurityTest`, `CheckoutCoreTest`, `ProdukPesananFiturTest`, `GoogleAuthTest`, `PasswordAuthTest`) |
| **Analisis Statis Mobile** | `dart --suppress-analytics analyze` | **PASS — No issues found!** |
| **Test Suite Mobile (Flutter)** | `flutter test --no-pub --suppress-analytics` | **PASS — 11/11 tests passed** (termasuk uji `AuthProvider` / `PengelolaAuth` dan `CartProvider` / `PengelolaKeranjang` + offline geocoding mock) |
| **APK Release Android** | `flutter build apk --release --suppress-analytics` | **PASS — `mobile/build/app/outputs/flutter-apk/MakanYuk!.apk`** (`65.774.273` bytes / `62.7 MB`, base URL produksi `https://artandyo.cloud/api`) |

---

## 2. Kepatuhan Kebutuhan Fungsional (PRD Bagian 2)

### 2.1 Aplikasi Mobile — Pembeli (`FR-MOB-*`)

| ID | Kebutuhan | Status | Bukti Kode & Verifikasi |
|---|---|---|---|
| `FR-MOB-01` | Registrasi & Login | **PASS** | `mobile/lib/halaman/halaman_daftar.dart`, `halaman_login.dart`, `backend/app/Services/AutentikasiPelangganService.php` (menerbitkan Bearer JWT HS256, disimpan terenkripsi via `SesiAuth` / `FlutterSecureStorage`). |
| `FR-MOB-02` | State Management `Provider` | **PASS** | `PengelolaAuth` (`typedef AuthProvider`) di `mobile/lib/pengelola/pengelola_auth.dart` dan `PengelolaKeranjang` (`typedef CartProvider`) di `mobile/lib/pengelola/pengelola_keranjang.dart` terdaftar di `MultiProvider` pada `mobile/lib/main.dart`, serta `PengelolaNotifikasi` & `PengelolaTema`. |
| `FR-MOB-03` | Katalog Produk | **PASS** | `mobile/lib/halaman/halaman_katalog.dart`, `halaman_semua_menu.dart`, `halaman_rincian_produk.dart` terhubung ke `GET /api/produk` & `/api/produk/{id}` (termasuk Box Penawaran Spesial & foto produk sinkron dari Admin). |
| `FR-MOB-04` | Keranjang & Checkout | **PASS** | `halaman_keranjang.dart` & `halaman_checkout.dart` terhubung ke `/api/keranjang` dan `POST /api/checkout` (idempoten via header `X-Kunci-Idempoten`, subtotal/ongkir/total dihitung server). |
| `FR-MOB-05` | Pembayaran Sandbox | **PASS** | `mobile/lib/halaman/halaman_pembayaran_xendit.dart` memuat `invoice_url` Xendit sandbox tanpa *secret key* di repositori mobile. |
| `FR-MOB-06` | Pelacakan Pesanan | **PASS** | `halaman_riwayat_pesanan.dart` & `halaman_detail_pesanan.dart` memanggil `GET /api/pesanan`, `GET /api/pesanan/{id}`, `GET /api/pesanan/{id}/tracking` (dilengkapi `riwayat_status`). |
| `FR-MOB-07` | Konfirmasi Pesanan Diterima | **PASS** | Tombol `Konfirmasi Pesanan Diterima` di `halaman_detail_pesanan.dart` aktif hanya pada status `dikirim`, memanggil `PATCH /api/pesanan/{id}/status` (`selesai`). |
| `FR-MOB-08` | Build APK Release | **PASS** | `mobile/lib/konfigurasi/konfigurasi.dart` memakai `https://artandyo.cloud/api` saat `kReleaseMode = true`; APK `MakanYuk!.apk` sudah dikompilasi ulang (`65.774.273` bytes). |

### 2.2 Backend & Panel Admin (`FR-WEB-*`)

| ID | Kebutuhan | Status | Bukti Kode & Verifikasi |
|---|---|---|---|
| `FR-WEB-01` | Login Admin | **PASS** | Middleware `PastikanAdmin` (`auth`, `admin`), rute `https://artandyo.cloud/admin/login` merespons `HTTP 200`. |
| `FR-WEB-02` | Kelola Produk (CRUD) | **PASS** | `Admin\ProdukController` (`index`, `create`, `store`, `edit`, `update`, `destroy`, `ubahStok`, `ubahKetersediaan`, `ubahPenawaranSpesial`), menulis ke DB Primary VPS 2 dan langsung tampil di API/Flutter. |
| `FR-WEB-03` | Daftar Pesanan & Riwayat Status | **PASS** | Tabel `riwayat_status_pesanan` + model `RiwayatStatusPesanan`, ditampilkan pada tabel **Riwayat Perubahan Status (Audit Trail)** di `backend/resources/views/admin/pesanan/show.blade.php` dengan aktor & timestamp WIB. |
| `FR-WEB-04` | Pemrosesan Pengiriman | **PASS** | `Admin\PesananController::ubahStatus` & `perbaruiTracking` (`diproses` → `dikirim` + nama/telepon/koordinat/ETA kurir) sinkron ke API tracking mobile. |
| `FR-WEB-05` | Log Notifikasi Pembayaran | **PASS** | Tabel `webhook_logs`, model `WebhookLog`, `Admin\WebhookLogController`, dan halaman `/admin/webhook-logs` (`resources/views/admin/webhook/index.blade.php`) mencatat `external_id`, `status_transaksi`, `signature_valid` (`VALID`/`INVALID`), `duplikat`, `http_status`, ip, dan `payload` JSON. |

### 2.3 Kontrak API, Stateless JWT, & Dokumentasi (`FR-API-*`)

| ID | Kebutuhan | Status | Bukti Live & Pengujian |
|---|---|---|---|
| `FR-API-01` | REST API Terstandar | **PASS** | Seluruh modul auth, produk, favorit, ulasan, keranjang, kurir, checkout, pesanan, promo, dan pembayaran dilayani via `/api/*`. |
| `FR-API-02` | Stateless JWT Lintas Server | **PASS** | `App\Support\JwtToken` (`HS256`) dengan `JWT_SECRET` identik di `.env` VPS 2 & VPS 3. Uji live: `POST /api/auth/register` di `server-3` menerbitkan JWT 3-segmen valid; 6x `GET /api/produk` terverifikasi `HTTP 200` di **kedua node (`server-2` dan `server-3`)**; logout mencabut sesi (`GET /api/auth/me` → `401`). |
| `FR-API-03` | Dokumentasi Swagger | **PASS** | `GET https://artandyo.cloud/api` (`HTTP 200`), `GET https://artandyo.cloud/api-docs` (`HTTP 200`), dan `GET https://artandyo.cloud/api/openapi.json` (`HTTP 200`) dengan skema `bearerAuth` bertipe `JWT`. |

### 2.4 Payment Gateway & Keamanan Webhook (`FR-PAY-*`)

| ID | Kebutuhan | Status | Bukti Kode & Pengujian |
|---|---|---|---|
| `FR-PAY-01` | Mode Sandbox Mandiri | **PASS** | Integrasi Xendit Invoice API (`XenditService`) memakai akun sandbox kelompok pada server backend. |
| `FR-PAY-02` | Keamanan Kunci Rahasia | **PASS** | `XENDIT_SECRET_KEY`, `XENDIT_CALLBACK_TOKEN`, dan `JWT_SECRET` hanya tersimpan di `.env` server; tidak ada secret key di `mobile/`. |
| `FR-PAY-03` | Verifikasi Signature Webhook | **PASS** | `XenditCallbackController` memeriksa `x-callback-token` dengan `hash_equals`. Uji live `POST /api/xendit/callback` dan `POST /api/webhooks/payment` memakai token palsu ditolak **`HTTP 401`** dan tercatat di `webhook_logs` (`signature_valid = 0`). |
| `FR-PAY-04` | Perubahan Status Eksklusif via Webhook | **PASS** | `PembayaranService::tanganiCallback` memindahkan `menunggu_pembayaran` → **`dibayar`** langsung dengan aktor `webhook_xendit`. Upaya klien mobile `PATCH /api/pesanan/{id}/status` ke `dibayar` ditolak **`HTTP 403`** (verified live & PHPUnit), dan admin dilarang menandai pesanan Xendit sebagai dibayar secara manual. |
| `FR-PAY-05` | Idempotensi Notifikasi Ganda | **PASS** | Callback Xendit `PAID` kedua mengembalikan `HTTP 200` (`"duplikat": true`) tanpa mengubah status, poin, maupun stok dua kali, dan tercatat di `webhook_logs` (`duplikat = true`). |

---

## 3. Arsitektur Terdistribusi, Bonus Docker & Stress Test (`NFR-INF-*`, `OPT-BON-*`, `STR-*`)

### 3.1 Audit Infrastruktur Live VPS

| ID | Komponen | Hasil Audit Live (`https://artandyo.cloud`) | Status |
|---|---|---|---|
| `NFR-INF-01` | Load Balancer Round Robin | `deploy/nginx/lb.conf` & VPS 1 `/etc/nginx/sites-enabled/loadbalancer` memakai `upstream backend_web_api` (10.0.167.56 & 10.0.167.43) dengan `keepalive 32`. | **PASS** |
| `NFR-INF-02` | Header Penanda Server (`X-Server-ID`) | Uji `curl -I` 6x berturut-turut ke `/up`: `Req1: server-2`, `Req2: server-3`, `Req3: server-2`, `Req4: server-3`, `Req5: server-2`, `Req6: server-3` (semua `HTTP 200`). | **PASS** |
| `NFR-INF-03` | Replikasi DB Primary–Replica | VPS 3 `SHOW REPLICA STATUS`: `Replica_IO_Running: Yes`, `Replica_SQL_Running: Yes`, `Seconds_Behind_Source: 0`, `Last_SQL_Error` kosong; tabel `webhook_logs` & `riwayat_status_pesanan` dari migrasi VPS 2 langsung ada di VPS 3. | **PASS** |
| `NFR-INF-04` | Uji Kegagalan (Failover) | Nginx LB dikonfigurasi dengan `max_fails=3 fail_timeout=30s` & `proxy_next_upstream error timeout http_502 http_503 http_504` serta `proxy_connect_timeout 5s`. | **PASS** |
| `NFR-INF-05` | Akses Publik dari Internet | Domain `https://artandyo.cloud` (TLS Let's Encrypt) dapat diakses publik dan menerima webhook eksternal. | **PASS** |
| `OPT-BON-01` | Kontainerisasi Docker (+3 poin Sister) | Tersedia `backend/Dockerfile`, `docker-compose.yml` (`lb`, `app-server-2`, `app-server-3`, `db-primary`, `redis`), dan konfigurasi `deploy/docker/`. | **PASS** |
| `OPT-BON-02` | Stress Test 100 User (+3 poin Sister) | Tersedia `loadtest/stress_100vu.js`, `loadtest/stress_100vu.py`, dan hasil eksekusi live pada tabel 3.2 di bawah. | **PASS** |

### 3.2 Hasil Eksekusi Stress Test 100 Pengguna Simultan (`STR-01`..`STR-05`)

Sumber: [`loadtest/HASIL_STRESS_TEST_100VU.md`](loadtest/HASIL_STRESS_TEST_100VU.md) setelah tuning PHP-FPM (`pm = dynamic`, `pm.max_children = 16`, `listen.backlog = 1024`) dan Nginx LB `keepalive 32`:

| ID | Metrik / Bukti | Hasil Terukur | Ambang Batas | Status |
|---|---|---|---|---|
| `STR-01` | Error Rate | **`0.0%`** (`0 / 9320` gagal, seluruh 9.320 request `HTTP 200`) | `< 5%` | **PASS** |
| `STR-02` | Latency P95 | **`925.09 ms`** (avg `385.73 ms`, p50 `330.0 ms`, min `63.65 ms`) | `p(95) < 2000 ms` | **PASS** |
| `STR-03` | Throughput | **`88.16 req/s`** stabil selama 105.72 detik (puncak 100 VU aktif) | Stabil selama sustain | **PASS** |
| `STR-04` | Distribusi `X-Server-ID` | `server-2`: **`4660` (`50.0%`)**, `server-3`: **`4660` (`50.0%`)** | Seimbang (~45%–55%) | **PASS** |
| `STR-05` | Artifak Uji Beban | Tersimpan di `loadtest/` dan dirujuk di `README.md` & laporan ini | Ada di GitHub | **PASS** |

---

## 4. Audit Per-Fitur & Per-Tombol (Tabel 5.3 & 5.4)

### 4.1 Tabel 5.3 — Frontend Mobile (Flutter)

| Layar / Fitur | Aksi UI → State & Endpoint | Status |
|---|---|---|
| **Registrasi** | `Daftar` → `PengelolaAuth.simpanSesi()` ← `POST /api/auth/register` | **PASS** |
| **Login** | `Login` → `PengelolaAuth.simpanSesi()` ← `POST /api/auth/login` (termasuk lockout 5x gagal) | **PASS** |
| **Katalog Produk** | Load awal / Pull-to-Refresh → `GET /api/produk` & `/api/produk/{id}` (incl. Penawaran Spesial) | **PASS** |
| **Detail Produk** | `Tambah ke Keranjang` → `PengelolaKeranjang.tambahItem()` → `POST /api/keranjang` (update badge via `notifyListeners()`) | **PASS** |
| **Keranjang** | `+`, `-`, `Hapus Item` → `PengelolaKeranjang.ubahJumlah()` / `hapusItem()` → `PUT/DELETE /api/keranjang/{id}` | **PASS** |
| **Checkout** | `Buat Pesanan` → `LayananApi.buatCheckout()` (`POST /api/checkout`) + `PengelolaKeranjang.kosongkan()` | **PASS** |
| **Pembayaran** | `Bayar Sekarang` → `POST /api/pesanan/{id}/pembayaran` → `HalamanPembayaranXendit` (WebView Invoice Sandbox) | **PASS** |
| **Lacak Pesanan** | Tab `Pesanan` & Rincian → `GET /api/pesanan`, `/api/pesanan/{id}/tracking` | **PASS** |
| **Konfirmasi Terima** | `Konfirmasi Pesanan Diterima` (hanya saat `dikirim`) → `PATCH /api/pesanan/{id}/status` (`selesai`) | **PASS** |
| **Akun / Profil** | `Keluar` → `PengelolaAuth.keluar()` + `PengelolaKeranjang.kosongkan()` → `POST /api/auth/logout` | **PASS** |

### 4.2 Tabel 5.4 — Backend & Web Admin

| Modul | Aksi / Endpoint Backend di VPS | Status |
|---|---|---|
| **Login Admin** | `POST /admin/login` (middleware `auth` + `admin`, pembeli ditolak) | **PASS** |
| **Kelola Produk (Tambah/Ubah/Hapus)** | `POST/PUT/DELETE /admin/produk` & `POST /api/produk` (tulis Primary S2, sinkron ke Replica S3 & Flutter) | **PASS** |
| **Daftar Pesanan & Audit Trail** | `GET /admin/pesanan/{id}` memuat `riwayatStatus` (timeline + aktor + timestamp) | **PASS** |
| **Proses Pengiriman & Tracking** | `PATCH /admin/pesanan/{id}/status` & `/tracking` (`diproses` → `dikirim` + resi/petugas/ETA) | **PASS** |
| **Log Notifikasi Webhook** | `GET /admin/webhook-logs` menampilkan seluruh log `VALID`/`INVALID` & penanda duplikat | **PASS** |
| **Webhook Handler** | `POST /api/xendit/callback` & `/api/webhooks/payment` (`401` signature palsu, `200` valid -> `dibayar` idempoten) | **PASS** |
| **Swagger UI** | `GET /api` & `GET /api-docs` (`HTTP 200`, OpenAPI 3.0 + Bearer JWT Authorize) | **PASS** |

---

## 5. Ceklis Pengumpulan Akademik (`ADM-01`..`ADM-06`)

| ID | Deliverable | Status | Catatan |
|---|---|---|---|
| `ADM-01` | Berkas Slide Presentasi (`UAS_Kelompok-01_Makanan.pptx`) | **ACTION NEEDED** | File PowerPoint template ITSK disiapkan oleh tim sebelum batas pengumpulan LMS H-1 presentasi; seluruh bukti & hasil stress test tersedia di laporan ini & `loadtest/HASIL_STRESS_TEST_100VU.md`. |
| `ADM-02` | Tautan Repositori GitHub | **PASS** | Kode mobile, backend, Docker, deploy VPS, & loadtest lengkap di branch `development`. |
| `ADM-03` | Kelengkapan `README.md` | **PASS** | Memuat cara jalan (lokal, HP, VPS, Docker, Stress Test), alamat server publik, akun uji, dan Pernyataan Pemakaian AI. |
| `ADM-04` | Kontribusi Git Commit (min. 5 per anggota) | **WARNING** | Bagus (`170+`), Nurul (`37`), Pandu (`29`), Erika (`14`), Mir'atus (`10`) sudah memenuhi; **Alifia Azzahra baru 4 commit** (kurang 1 commit lagi dari akun GitHub Alifia). |
| `ADM-05` | Tautan Aplikasi Web Admin & Swagger Aktif | **PASS** | `https://artandyo.cloud/admin` dan `https://artandyo.cloud/api-docs` aktif `HTTP 200`. |
| `ADM-06` | Berkas APK Release | **PASS** | `mobile/build/app/outputs/flutter-apk/MakanYuk!.apk` (`65.774.273` bytes) menunjuk ke `https://artandyo.cloud/api`. |
