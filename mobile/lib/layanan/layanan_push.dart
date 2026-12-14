import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../pengelola/pengelola_notifikasi.dart';
import 'layanan_api.dart';
import 'sesi_auth.dart';
import '../umum/notifikasi_atas.dart';

/// Push notification Firebase Cloud Messaging.
///
/// Tanpa `google-services.json` / opsi Firebase, [inisialisasi] berhenti
/// diam-diam dan aplikasi tetap berjalan normal.
class LayananPush {
  LayananPush._();

  static final LayananApi _api = LayananApi();
  static bool _siap = false;

  /// Dipanggil main agar notifikasi latar depan memperbarui lencana.
  static Future<void> inisialisasi(PengelolaNotifikasi pengelola) async {
    try {
      await _mulaiFirebase();

      final messaging = FirebaseMessaging.instance;

      await messaging.requestPermission();

      FirebaseMessaging.onMessage.listen((pesan) {
        pengelola.segarkan();

        final notifikasi = pesan.notification;
        final judul = notifikasi?.title?.trim();
        final isi = notifikasi?.body?.trim();
        if ((judul != null && judul.isNotEmpty) ||
            (isi != null && isi.isNotEmpty)) {
          tampilkanNotifikasiAtas(
            judul != null && judul.isNotEmpty ? judul : 'MakanYuk!',
            isi ?? '',
          );
        }
      });

      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _daftarkan(token);
      }

      messaging.onTokenRefresh.listen(_daftarkan);

      _siap = true;
    } catch (e) {
      // Proyek Firebase belum dikonfigurasi di build ini.
      debugPrint('[push] tidak aktif: $e');
    }
  }

  /// Memastikan token perangkat terdaftar setelah pengguna masuk.
  static Future<void> daftarkanSekarang() async {
    if (!_siap || !SesiAuth.sudahMasuk) return;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _daftarkan(token);
      }
    } catch (_) {
      // Push bukan jalur kritis; coba lagi pada login berikutnya.
    }
  }

  /// Menghapus token saat keluar agar push akun lama tidak bocor ke akun baru.
  static Future<void> lupakanToken() async {
    if (!_siap) return;

    try {
      final messaging = FirebaseMessaging.instance;
      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _api.hapusTokenPerangkat(token);
      }
      await messaging.deleteToken();
    } catch (_) {
      // Token di server tetap dibersihkan saat perangkat memakai akun lain.
    }
  }

  static Future<void> _daftarkan(String token) async {
    if (!SesiAuth.sudahMasuk) return;

    try {
      await _api.simpanTokenPerangkat(token);
    } catch (_) {
      // Dicoba lagi saat token diperbarui atau login berikutnya.
    }
  }

  /// Pakai opsi dari `--dart-define` bila diisi, selain itu google-services.json.
  static Future<void> _mulaiFirebase() async {
    const project = String.fromEnvironment('FIREBASE_PROJECT_ID');

    if (project.isEmpty) {
      await Firebase.initializeApp();
      return;
    }

    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
        appId: String.fromEnvironment('FIREBASE_APP_ID'),
        messagingSenderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
        projectId: project,
        storageBucket: String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
      ),
    );
  }
}
