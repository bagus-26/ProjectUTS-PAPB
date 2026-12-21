import 'package:flutter/foundation.dart';

/// Konfigurasi aplikasi MakanYuk! (Kelompok 1)
///
/// Berkas ini menjadi satu-satunya tempat alamat server diatur,
/// sesuai PRD Bagian 7.5 (`konfigurasi/konfigurasi.dart`).
class Konfigurasi {
  Konfigurasi._();

  static const String _baseUrlOverride = String.fromEnvironment('API_BASE_URL');

  /// Server produksi dipakai pada build release agar APK yang dibagikan tidak
  /// menunjuk ke localhost. Build debug tetap memakai server pengembangan.
  static const String _baseUrlProduksi = 'https://artandyo.cloud/api';

  /// Alamat server pengembangan. Bisa dioverride dengan `--dart-define`.
  ///
  /// Android Emulator menggunakan alamat khusus untuk mengakses komputer host.
  /// Untuk perangkat fisik atau emulator lain, gunakan `API_BASE_URL`.
  static String get baseUrl {
    if (_baseUrlOverride.isNotEmpty) {
      return _baseUrlOverride;
    }

    if (kReleaseMode) {
      return _baseUrlProduksi;
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'http://10.0.2.2:8000/api',
      _ => 'http://localhost:8000/api',
    };
  }

  /// OAuth Client ID tipe Web dari Google Cloud Console.
  ///
  /// Dapat dioverride lewat `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`.
  /// Nilai ini sama dengan `GOOGLE_CLIENT_ID` di backend.
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '490339052144-crl4m5n8q5tf3la56l9nrmdpmo9udd4e.apps.googleusercontent.com',
  );

  /// OAuth Client ID tipe iOS, hanya diperlukan untuk build iOS.
  static const String googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
  );

  /// Batas waktu setiap permintaan: 10 detik (PRD Bagian 4.3 butir 7).
  /// Bila lewat, pengguna memperoleh galat `GalatBatasWaktu` + tombol coba lagi.
  static const Duration batasWaktu = Duration(seconds: 10);

  /// Origin server tanpa akhiran `/api`, misalnya `https://artandyo.cloud`
  /// atau `http://10.0.2.2:8000`.
  static String get originServer {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || uri.scheme.isEmpty || uri.host.isEmpty) {
      return baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    }
    return '${uri.scheme}://${uri.authority}';
  }

  /// Menormalkan URL gambar produk dari backend:
  /// * jalur relatif (`/storage/...`, `storage/...`, `/api/produk/.../gambar`)
  ///   digabung dengan [originServer],
  /// * host pengembangan (`localhost`, `127.0.0.1`, `10.0.2.2`) otomatis
  ///   diselaraskan ke host [baseUrl] bila berbeda (mis. di HP fisik / produksi).
  static String? normalisasiUrlGambar(String? rawUrl) {
    final bersih = rawUrl?.trim();
    if (bersih == null || bersih.isEmpty) return null;
    if (bersih.startsWith('data:')) return bersih;

    final baseUri = Uri.tryParse(baseUrl);
    final origin = originServer;

    if (!bersih.contains('://')) {
      if (bersih.startsWith('//')) {
        final skema = (baseUri != null && baseUri.scheme.isNotEmpty)
            ? baseUri.scheme
            : 'https';
        return '$skema:$bersih';
      }
      final jalur = bersih.startsWith('/') ? bersih : '/$bersih';
      return '$origin$jalur';
    }

    final uri = Uri.tryParse(bersih);
    if (uri == null) return bersih;

    const hostLokal = {'localhost', '127.0.0.1', '10.0.2.2'};
    if (baseUri != null &&
        baseUri.host.isNotEmpty &&
        hostLokal.contains(uri.host.toLowerCase()) &&
        uri.host.toLowerCase() != baseUri.host.toLowerCase()) {
      return uri
          .replace(
            scheme: baseUri.scheme,
            host: baseUri.host,
            port: baseUri.hasPort ? baseUri.port : null,
          )
          .toString();
    }

    return bersih;
  }
}
