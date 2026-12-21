# Deploy 3 VPS — MakanYuk!

Topologi yang dipakai:

| VPS | Publik | Privat | Peran |
|---|---|---|---|
| 1 | `202.10.41.65` | `10.0.166.225` | Nginx load balancer, Redis bersama, TLS |
| 2 | `202.10.42.67` | `10.0.167.56` | Laravel A, MySQL master, queue worker |
| 3 | `202.10.42.48` | `10.0.167.43` | Laravel B, MySQL replica, queue worker |

Domain aplikasi saat ini: **https://artandyo.cloud** (sertifikat TLS juga
mencakup `www.artandyo.cloud` dan domain cadangan `202.10.41.65.sslip.io`).
Bila sertifikat diterbitkan ulang, cukup pastikan `server_name` sesuai,
terbitkan sertifikat baru lewat Certbot, dan perbarui `APP_URL` + `API_BASE_URL`.

## Prasyarat server (Ubuntu 24.04)

PHP **8.3** (bawaan Ubuntu 24.04) sudah cukup. Tidak perlu PPA Ondrej.

| VPS | Paket |
|---|---|
| 1 | `nginx`, `redis-server`, `certbot`, `python3-certbot-nginx`, `ufw` |
| 2 dan 3 | `nginx`, `mysql-server`, `supervisor`, `git`, `unzip`, `curl`, `ca-certificates`, PHP 8.3 + ekstensi, Composer 2 |

```bash
# VPS 1
sudo apt update
sudo apt install -y nginx redis-server certbot python3-certbot-nginx ufw

# VPS 2 dan 3
sudo apt update
sudo apt install -y nginx mysql-server supervisor git unzip curl ca-certificates \
  php8.3-fpm php8.3-cli php8.3-mysql php8.3-mbstring php8.3-xml \
  php8.3-curl php8.3-zip php8.3-redis php8.3-intl php8.3-bcmath php8.3-opcache
curl -sS https://getcomposer.org/installer | php
sudo mv composer.phar /usr/local/bin/composer
```

Node/npm tidak perlu: panel admin memakai `public/css` dan `public/js` biasa,
bukan Vite. `php8.3-redis` wajib karena `REDIS_CLIENT=phpredis`.

Port: VPS 1 membuka 80/443 publik dan 6379 hanya dari `10.0.160.0/19`.
VPS 2/3 membuka 80 hanya dari `10.0.166.225` dan 3306 hanya dari
`10.0.160.0/19`.

## Alur Git (penting)

Repo: `https://github.com/bagus-26/ProjectUTS-PAPB.git`, branch
**`development`**. Setiap push menjalankan GitHub Actions: job `Backend`
(tes + audit) dan `Mobile` (analyze + test). Bila keduanya lulus, job
`Deploy` SSH ke VPS 2 lalu VPS 3, reset ke commit yang diuji, dan menjalankan
`deploy.sh` (migrasi hanya di VPS 2), kemudian memperbarui konfigurasi LB di
VPS 1. Rahasia yang dibutuhkan: `VPS_SSH_KEY`, yang harus bisa login sebagai
root ke ketiga VPS.

Server juga bisa menarik manual:

```bash
# di VPS 2 dan VPS 3
cd /var/www/makanyuk
git pull --ff-only origin development
bash deploy/deploy.sh /var/www/makanyuk
```

`deploy.sh` menjalankan `composer install --no-dev`, `storage:link`,
`config:cache`, `route:cache`, `view:cache`, dan `queue:restart`. Tambahkan
`--migrate` hanya di VPS 2 bila ada migrasi baru:

```bash
bash deploy/deploy.sh /var/www/makanyuk --migrate
```

File `.env` tidak ikut Git. Simpan nilai produksi hanya di server. Jangan
commit `.env`, service account Firebase, atau kunci Xendit produksi.

## Urutan pemasangan

1. **VPS 1** — Nginx LB (`nginx/lb.conf`), Redis (`redis/redis.conf`), lalu
   sertifikat:
   `certbot certonly --webroot -w /var/www/html --cert-name 202.10.41.65.sslip.io -d artandyo.cloud -d www.artandyo.cloud -d 202.10.41.65.sslip.io`.
2. **VPS 2** — MySQL master (`mysql/master.cnf`). Pastikan
   `binlog_do_db` tidak diisi dan `SHOW MASTER STATUS` menunjukkan
   `Binlog_Do_DB` kosong. Clone repo ke `/var/www/makanyuk`, isi
   `backend/.env` dari `env.production.example`, lalu:
   ```bash
   cd /var/www/makanyuk/backend
   php artisan migrate --seed --force
   php artisan storage:link
   php artisan admin:buat --email=admin@makanyuk.my.id --name="Admin"
   ```
   Pasang `nginx/app.conf` dan `supervisor/worker.conf`.
3. **VPS 3** — MySQL replica (`mysql/replica.cnf` + `mysql/replication.sql`),
   clone repo, `.env` sama tetapi `DB_WRITE_HOST=10.0.167.56`. Jangan jalankan
   `migrate` di sini. Pastikan `SHOW REPLICA STATUS` menunjukkan
   `Replica_IO_Running` dan `Replica_SQL_Running` = `Yes`.
4. Isi `TRUSTED_PROXIES=10.0.166.225`, lalu `php artisan config:cache` di
   kedua server app.
5. Arahkan `API_BASE_URL` Flutter ke `https://artandyo.cloud/api`.

## Catatan operasional

- Replica MySQL memakai `DB_READ_HOST`. Bila muncul 401 sesaat setelah login
  (replica tertinggal), kosongkan `DB_READ_HOST` sementara atau arahkan ke
  master.
- Panel admin dan gambar upload selalu diarahkan LB ke VPS 2 agar satu sumber
  file.
- Webhook Xendit juga selalu ke VPS 2.
- `GET /up` adalah endpoint pemeriksaan layanan. Nginx memakai deteksi
  kegagalan pasif (`max_fails=1`, `fail_timeout=15s`), bukan pemeriksaan aktif.
- Replikasi adalah redundansi data, bukan automatic failover database. Saat
  VPS 2 mati, ikuti prosedur manual di bawah agar write tidak terus mengarah ke
  master yang mati.

## Failover database VPS 2 -> VPS 3

1. Matikan/fence VPS 2 melalui panel Rumahweb. Jangan hanya mengandalkan
   timeout jaringan: VPS 2 harus dipastikan tidak dapat menerima write.
2. Di VPS 3, jalankan:
   ```bash
   sudo bash /var/www/makanyuk/deploy/scripts/promote-vps3.sh --confirm-vps2-fenced
   ```
   Skrip ini menghentikan status replika, menonaktifkan `read_only`, mengubah
   konfigurasi MySQL menjadi primary, serta mengubah `.env` VPS 3 agar baca dan
   tulis memakai MySQL lokal. Karena replikasi MySQL asynchronous, transaksi
   yang belum sempat direplikasi bisa hilang.
3. Di VPS 1, jalankan:
   ```bash
   sudo bash /var/www/makanyuk/deploy/scripts/failover-lb-vps1.sh
   ```
   Skrip ini memindahkan upstream `backend_master` ke VPS 3 lalu reload Nginx.
4. Verifikasi:
   ```bash
   curl -fsS https://artandyo.cloud/up
   curl -fsS https://artandyo.cloud/api/produk
   mysql -uroot -e "SELECT @@read_only, @@super_read_only;"
   ```
   Hasil yang benar di VPS 3 adalah `0` untuk kedua nilai tersebut.

Jangan menjalankan kembali VPS 2 sebagai primary lama. Setelah VPS 2 pulih,
provision ulang VPS 2 sebagai replika dari VPS 3 atau lakukan pemulihan dengan
backup MySQL yang konsisten. CI/CD mempertahankan upstream master aktif saat
mengirim ulang konfigurasi LB, jadi deploy biasa tidak membatalkan failover.
- RAM tiap VPS hanya 1 GB: MySQL memakai buffer pool 64 MB,
  `performance_schema=OFF`, PHP-FPM `ondemand`, dan swap tambahan 1 GB.
- Redis memakai `maxmemory 192mb`, `volatile-lru`, dan AOF `everysec` supaya
  job antrean tidak hilang saat restart.
- Kunci Xendit yang terpasang saat ini adalah kunci **development** (mode tes).
  Ganti dengan kunci produksi sebelum menerima uang nyata.

## Push notification (FCM)

Push bersifat opsional: tanpa langkah ini, lonceng notifikasi di aplikasi tetap
berfungsi, hanya tanpa pop-up saat aplikasi tertutup.

1. Buat proyek Firebase, tambahkan aplikasi Android
   `com.example.projek_makanyuk`, lalu catat `apiKey`, `appId` (Android),
   `messagingSenderId`, `projectId`, dan `storageBucket`.
2. Di Firebase Console → Project settings → Service accounts, buat private key,
   simpan di server sebagai
   `/var/www/makanyuk/backend/storage/firebase.json`.
3. Isi `.env` server:
   ```
   FIREBASE_PROJECT_ID=nama-proyek
   FIREBASE_CREDENTIALS=/var/www/makanyuk/backend/storage/firebase.json
   ```
4. Pastikan queue worker menyala (`supervisor/worker.conf`).
5. Build ulang aplikasi dengan lima nilai dari langkah 1:
   ```
   flutter build appbundle \
     --dart-define=API_BASE_URL=https://artandyo.cloud/api \
     --dart-define=FIREBASE_PROJECT_ID=nama-proyek \
     --dart-define=FIREBASE_API_KEY=... \
     --dart-define=FIREBASE_APP_ID=1:...:android:... \
     --dart-define=FIREBASE_SENDER_ID=... \
     --dart-define=FIREBASE_STORAGE_BUCKET=nama-proyek.firebasestorage.app
   ```

Token perangkat didaftarkan aplikasi otomatis saat login dan dihapus saat logout.
