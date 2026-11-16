import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../konfigurasi/konfigurasi.dart';

class LayananGoogleException implements Exception {
  final String pesan;

  const LayananGoogleException(this.pesan);
}

/// Membungkus Google Sign-In agar inisialisasi hanya terjadi sekali.
class LayananGoogle {
  LayananGoogle._();

  static bool _siap = false;

  static Future<void> siapkan() async {
    if (_siap) return;

    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw const LayananGoogleException(
        'Login Google hanya tersedia di Android atau iOS.',
      );
    }

    if (Konfigurasi.googleServerClientId.isEmpty) {
      throw const LayananGoogleException(
        'GOOGLE_SERVER_CLIENT_ID belum diatur. Jalankan aplikasi dengan '
        '--dart-define=GOOGLE_SERVER_CLIENT_ID=<client id web>.',
      );
    }

    final clientId = switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS =>
        Konfigurasi.googleIosClientId,
      _ => '',
    };

    await GoogleSignIn.instance.initialize(
      clientId: clientId.isEmpty ? null : clientId,
      serverClientId: Konfigurasi.googleServerClientId,
    );
    _siap = true;
  }

  /// Mengembalikan ID token Google, atau `null` bila dibatalkan pengguna.
  static Future<String?> masuk() async {
    await siapkan();

    final akun = await GoogleSignIn.instance.authenticate();
    return akun.authentication.idToken;
  }

  static Future<void> keluar() async {
    if (!_siap) return;

    await GoogleSignIn.instance.signOut();
  }
}
