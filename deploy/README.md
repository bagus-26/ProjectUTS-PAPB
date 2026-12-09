# Deploy 3 VPS — MakanYuk!

Topologi yang didukung:

| VPS | Peran | Jalan di sini |
|---|---|---|
| VPS 1 (publik) | Load balancer + Redis bersama | Nginx LB, Redis 7, TLS |
| VPS 2 | Laravel A + MySQL master | PHP-FPM, Nginx, MySQL 8 |
| VPS 3 | Laravel B + MySQL replica | PHP-FPM, Nginx, MySQL 8 |

Semua sesi, cache, antrean, dan token perangkat ada di Redis VPS 1, jadi kedua
server Laravel bisa melayani pengguna mana pun tanpa saling mengenal.

## Urutan pemasangan

1. **VPS 1** — pasang Nginx + Redis, lalu salin `nginx/lb.conf` dan
   `redis/redis.conf`. Buka 80/443 ke publik, 6379 hanya ke IP privat VPS 2/3.
2. **VPS 2** — MySQL master (`mysql/master.cnf`), clone repo, isi
   `.env` dari `env.production.example`, jalankan
   `php artisan key:generate && php artisan migrate --seed`, lalu
   `php artisan storage:link` dan
   `chown -R www-data:www-data storage bootstrap/cache`.
   Pasang `nginx/app.conf` dan `supervisor/worker.conf`.
   Ganti akun admin bawaan:
   `php artisan admin:buat --email=admin@domain.com --name="Admin"`.
3. **VPS 3** — MySQL replica (`mysql/replica.cnf` + `mysql/replication.sql`),
   clone repo, `.env` sama tetapi `DB_WRITE_HOST` tetap ke VPS 2. Jangan
   jalankan `migrate` di sini.
4. Arahkan domain ke IP VPS 1, terbitkan sertifikat:
   `certbot --nginx -d makan.example.com`.
5. Isi `TRUSTED_PROXIES` di `.env` dengan IP privat VPS 1, lalu
   `php artisan config:cache` di kedua server app.

Ganti semua `10.0.0.x` dan `makan.example.com` dengan milik Anda.

## Deploy versi baru

```bash
# di VPS 2 atau 3
bash deploy/deploy.sh /var/www/makanyuk
# hanya sekali, di VPS 2, bila ada migrasi baru:
bash deploy/deploy.sh /var/www/makanyuk --migrate
```

Script menarik kode, memasang dependensi produksi, membangun cache, dan
me-restart queue worker. Nama service PHP-FPM menyesuaikan distro Anda
(`php8.4-fpm`).

## Push notification (FCM)

Push bersifat opsional: tanpa langkah ini, lonceng notifikasi di aplikasi tetap
berfungsi, hanya tanpa pop-up saat aplikasi tertutup.

1. Buat proyek Firebase, tambahkan aplikasi Android
   `com.example.projek_makanyuk`, lalu catat `apiKey`, `appId` (Android),
   `messagingSenderId`, `projectId`, dan `storageBucket` dari Project settings.
2. Di Firebase Console → Project settings → Service accounts, buat private key,
   simpan di server sebagai `/var/www/makanyuk/backend/storage/firebase.json`.
3. Isi `.env` server:
   ```
   FIREBASE_PROJECT_ID=nama-proyek
   FIREBASE_CREDENTIALS=/var/www/makanyuk/backend/storage/firebase.json
   ```
4. Pastikan queue worker menyala (`supervisor/worker.conf`).
5. Build ulang aplikasi dengan lima nilai dari langkah 1:
   ```
   flutter build appbundle \
     --dart-define=API_BASE_URL=https://makan.example.com/api \
     --dart-define=FIREBASE_PROJECT_ID=nama-proyek \
     --dart-define=FIREBASE_API_KEY=... \
     --dart-define=FIREBASE_APP_ID=1:...:android:... \
     --dart-define=FIREBASE_SENDER_ID=... \
     --dart-define=FIREBASE_STORAGE_BUCKET=nama-proyek.firebasestorage.app
   ```

Token perangkat didaftarkan aplikasi otomatis saat login dan dihapus saat logout.

## Catatan

- Replica MySQL memakai `DB_READ_HOST`. Bila muncul 401 sesaat setelah login
  (replica masih tertinggal), kosongkan `DB_READ_HOST` sampai lag replikasi
  turun.
- `public/` adalah satu-satunya folder yang dilayani Nginx.
- Health check LB memakai `GET /up` (bawaan Laravel).
