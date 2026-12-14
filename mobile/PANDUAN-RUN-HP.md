# Menjalankan MakanYuk! di HP Android (Windows)

Panduan ini untuk menjalankan aplikasi Flutter di HP Android fisik yang tersambung
ke laptop lewat kabel USB. HP dan laptop harus berada di jaringan Wi-Fi yang sama
agar aplikasi di HP dapat mengakses backend Laravel di laptop.

## 1. Persiapan

Pasang dan siapkan:

- Flutter yang menyertakan Dart 3.13.3 atau lebih baru.
- Android Studio dan Android SDK Platform-Tools (`adb`).
- PHP 8.3 atau lebih baru, Composer, dan MySQL 8.
- HP Android, kabel data USB, dan akses ke jaringan Wi-Fi yang sama dengan laptop.

Periksa Flutter dan Android sebelum mulai:

```powershell
flutter --version
flutter doctor
```

Di HP, aktifkan **Opsi developer** dan **USB debugging**, sambungkan kabel,
lalu setujui permintaan debugging yang muncul di layar HP. Pastikan perangkat
terdeteksi:

```powershell
flutter devices
```

Catat ID HP yang ditampilkan. Jika belum muncul, periksa kabel data, pengaturan
USB debugging, dan status perangkat dengan `adb devices`.

## 2. Siapkan backend Laravel

Buka PowerShell pertama di folder proyek. Perintah berikut menyiapkan dependensi
satu kali:

```powershell
cd backend
composer install
if (-not (Test-Path .env)) {
    Copy-Item .env.example .env
    php artisan key:generate
}
```

Buat database MySQL bernama `FastFoodUTS`, lalu sesuaikan `DB_HOST`, `DB_PORT`,
`DB_DATABASE`, `DB_USERNAME`, dan `DB_PASSWORD` di `backend/.env` dengan MySQL
di laptop tersebut. Jika `backend/.env` sudah ada tetapi `APP_KEY` masih kosong,
buat app key satu kali dengan `php artisan key:generate`. Isi database dengan
migrasi serta data demo:

```powershell
php artisan migrate --seed
```

Jalankan server Laravel dan biarkan terminal ini tetap terbuka:

```powershell
php artisan serve --host=0.0.0.0 --port=8000
```

Opsi `--host=0.0.0.0` diperlukan agar HP dapat mengakses server melalui Wi-Fi.
Jangan gunakan `php artisan migrate:fresh`, karena perintah itu menghapus isi
database.

## 3. Siapkan alamat Wi-Fi yang sedang dipakai

Jalankan di PowerShell kedua. Perintah ini memilih IPv4 dari adaptor Wi-Fi aktif
yang memiliki gateway, sehingga tidak mengambil alamat adaptor virtual seperti
VMware. IP akan menyesuaikan otomatis saat laptop berpindah jaringan:

```powershell
$wifi = Get-NetIPConfiguration |
    Where-Object {
        $_.NetAdapter.Status -eq 'Up' -and
        $_.InterfaceAlias -match 'Wi-Fi|Wireless|WLAN' -and
        $_.IPv4Address -and
        $_.IPv4DefaultGateway
    } |
    Select-Object -First 1
if (-not $wifi) { throw 'Adaptor Wi-Fi aktif dengan IPv4 dan gateway tidak ditemukan.' }
$ip = [string]$wifi.IPv4Address.IPAddress
$apiUrl = "http://${ip}:8000/api"
$healthUrl = "http://${ip}:8000/up"
Write-Output "Backend: $apiUrl"
(Invoke-WebRequest -UseBasicParsing $healthUrl).StatusCode
```

Pastikan hasil pemeriksaan adalah `200` sebelum menjalankan aplikasi. Jika
kampus membatasi koneksi antarperangkat Wi-Fi, gunakan alternatif USB di bagian
kendala umum; jangan membuka port backend ke jaringan **Public**.

## 4. Jalankan aplikasi di HP

Di PowerShell kedua, dari folder proyek:

```powershell
cd mobile
flutter pub get
flutter run -d e43b9732 "--dart-define=API_BASE_URL=$apiUrl"
```

Jalankan perintah ini pada jendela PowerShell yang sama agar `$apiUrl` tetap
tersedia. Ganti `e43b9732` dengan ID HP dari `flutter devices`. Perintah ini
mengompilasi, memasang, dan membuka aplikasi di HP. Terminal `flutter run` dapat
dibiarkan aktif: tekan `r` untuk hot reload dan `R` untuk hot restart.

## 5. Buat APK debug

Untuk membuat APK yang bisa dipasang di HP, jalankan perintah berikut dari folder
`mobile` dengan IP laptop yang benar:

```powershell
flutter build apk --debug "--dart-define=API_BASE_URL=$apiUrl"
```

Jalankan pada jendela PowerShell yang sama dengan langkah sebelumnya. Jika IP
jaringan berubah, jalankan kembali deteksi Wi-Fi pada langkah 3 lalu build ulang.

APK berada di:

```text
mobile\build\app\outputs\flutter-apk\app-debug.apk
```

APK menyimpan alamat backend yang diberikan ketika build. Jika IP laptop berubah,
build ulang APK dengan alamat yang baru. HP yang menjalankan APK juga harus
berada di Wi-Fi yang sama dengan laptop server, dan backend harus tetap aktif.
APK debug ditujukan untuk pengujian, bukan distribusi produksi.

## 6. Kendala umum

- **Perangkat tidak terdeteksi:** aktifkan USB debugging, setujui dialog di HP,
  coba kabel USB lain yang mendukung transfer data, lalu jalankan `flutter devices`.
- **Koneksi timeout:** pastikan backend masih berjalan, alamat IP terbaru sudah
  digunakan, kedua perangkat berada di jaringan yang sama, dan Firewall Windows
  mengizinkan TCP port 8000 pada jaringan Private.
- **Wi-Fi kampus mengisolasi perangkat:** sambungkan HP lewat USB dengan USB
  debugging aktif, lalu gunakan ADB reverse agar tidak perlu membuka port backend
  ke jaringan kampus:

  ```powershell
  adb reverse tcp:8000 tcp:8000
  flutter run -d e43b9732 --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
  ```

  Ganti ID perangkat sesuai hasil `flutter devices`.
- **Jangan gunakan `localhost` atau `127.0.0.1` pada HP** kecuali setelah
  menjalankan `adb reverse tcp:8000 tcp:8000`; tanpa ADB reverse, alamat itu
  menunjuk ke HP itu sendiri, bukan laptop backend.
- **Respons 401 pada endpoint API:** endpoint dilindungi autentikasi; kode 401
  saat diuji tanpa autentikasi berarti server dapat dijangkau. Untuk memastikan
  data demo tersedia, jalankan `php artisan migrate --seed`.
- **Build pertama lebih lama:** Gradle perlu mengompilasi plugin Android.
  Proyek ini menonaktifkan cache incremental Kotlin di
  `android/gradle.properties` untuk menghindari kegagalan cache lintas drive
  pada Windows; build berikutnya biasanya lebih cepat.

Jangan membagikan `backend/.env`; file tersebut memuat konfigurasi lokal dan app
key untuk backend masing-masing.
