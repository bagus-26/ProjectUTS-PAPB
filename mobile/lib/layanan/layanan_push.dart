import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../pengelola/pengelola_notifikasi.dart';
import '../umum/bahasa.dart';
import '../umum/navigasi_notifikasi.dart';
import 'layanan_api.dart';
import 'layanan_perangkat.dart';
import 'sesi_auth.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage pesan) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

/// Push notification Firebase Cloud Messaging.
///
/// Menampilkan notifikasi di bilah OS Android (di luar APK) baik saat aplikasi
/// aktif, di latar belakang, maupun ditutup, serta membuka detail saat diketuk.
class LayananPush {
  LayananPush._();

  static final LayananApi _api = LayananApi();
  static bool _siap = false;
  static Map<String, dynamic>? _payloadAwal;

  /// Dipanggil main agar notifikasi OS Android, lencana lonceng, dan deep-link aktif.
  static Future<void> inisialisasi(PengelolaNotifikasi pengelola) async {
    await LayananPerangkat.inisialisasi();

    try {
      await _mulaiFirebase();

      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final messaging = FirebaseMessaging.instance;

      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await LayananPerangkat.mintaIzinNotifikasi();

      FirebaseMessaging.onMessage.listen((pesan) {
        final notifIdStr = pesan.data['notifikasi_id']?.toString();
        final notifId = int.tryParse(notifIdStr ?? '');
        if (notifId != null) {
          pengelola.tandaiSudahTampilOs(notifId);
        }
        unawaited(pengelola.segarkan(tampilkanPushBaru: false));

        final notifikasi = pesan.notification;
        final judul = notifikasi?.title?.trim() ?? pesan.data['judul']?.toString().trim();
        final isi = notifikasi?.body?.trim() ?? pesan.data['pesan']?.toString().trim();
        if ((judul != null && judul.isNotEmpty) || (isi != null && isi.isNotEmpty)) {
          unawaited(
            LayananPerangkat.tampilkanNotifikasiOs(
              id: notifId,
              judul: judul != null && judul.isNotEmpty
                  ? Bahasa.t(judul)
                  : 'MakanYuk!',
              pesan: Bahasa.t(isi ?? ''),
              data: Map<String, dynamic>.from(pesan.data),
            ),
          );
        }
      });

      FirebaseMessaging.onMessageOpenedApp.listen((pesan) {
        pengelola.segarkan(tampilkanPushBaru: false);
        NavigasiNotifikasi.bukaDariPayload(Map<String, dynamic>.from(pesan.data));
      });

      final pesanAwal = await messaging.getInitialMessage();
      if (pesanAwal != null) {
        _payloadAwal = Map<String, dynamic>.from(pesanAwal.data);
      }

      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _daftarkan(token);
      }

      messaging.onTokenRefresh.listen(_daftarkan);

      _siap = true;
    } catch (e) {
      debugPrint('[push] tidak aktif: $e');
    }
  }

  /// Membuka halaman tujuan jika app diluncurkan dari notifikasi OS / FCM.
  static void prosesTertundaJikaSiap() {
    LayananPerangkat.prosesTertundaJikaSiap();
    final peta = _payloadAwal;
    if (peta == null) return;
    _payloadAwal = null;
    NavigasiNotifikasi.bukaDariPayload(peta);
  }

  /// Memastikan token perangkat terdaftar setelah pengguna masuk.
  static Future<void> daftarkanSekarang() async {
    await LayananPerangkat.mintaIzinNotifikasi();
    if (!_siap || !SesiAuth.sudahMasuk) return;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _daftarkan(token);
      }
    } catch (_) {}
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
    } catch (_) {}
  }

  static Future<void> _daftarkan(String token) async {
    if (!SesiAuth.sudahMasuk) return;

    try {
      await _api.simpanTokenPerangkat(token);
    } catch (_) {}
  }

  /// Pakai opsi dari `--dart-define` bila diisi, selain itu google-services.json.
  static Future<void> _mulaiFirebase() async {
    if (Firebase.apps.isNotEmpty) return;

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
