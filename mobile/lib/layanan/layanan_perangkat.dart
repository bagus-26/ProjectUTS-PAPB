import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../umum/navigasi_notifikasi.dart';

/// Jembatan native Android untuk notifikasi OS (di luar APK) dan izin kamera/notifikasi.
class LayananPerangkat {
  LayananPerangkat._();

  static const MethodChannel _kanal = MethodChannel(
    'com.kelompok1.makanyuk/perangkat',
  );

  static bool _terpasang = false;
  static Map<String, dynamic>? _payloadTertunda;

  static bool get _adalahAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> inisialisasi() async {
    if (!_adalahAndroid || _terpasang) return;
    _terpasang = true;

    _kanal.setMethodCallHandler((panggilan) async {
      if (panggilan.method == 'padaNotifikasiDiketuk') {
        final mentah = panggilan.arguments?.toString();
        if (mentah != null && mentah.trim().isNotEmpty) {
          _tanganiJsonPayload(mentah);
        }
      }
    });

    try {
      final awal = await _kanal.invokeMethod<String>('ambilNotifikasiAwal');
      if (awal != null && awal.trim().isNotEmpty) {
        _tanganiJsonPayload(awal);
      }
    } catch (_) {
      // Abaikan bila channel belum siap saat test widget.
    }
  }

  static void _tanganiJsonPayload(String jsonTeks) {
    try {
      final decoded = jsonDecode(jsonTeks);
      if (decoded is Map) {
        final peta = Map<String, dynamic>.from(decoded);
        if (kunciNavigator.currentState == null) {
          _payloadTertunda = peta;
        } else {
          NavigasiNotifikasi.bukaDariPayload(peta);
        }
      }
    } catch (_) {}
  }

  static void prosesTertundaJikaSiap() {
    final peta = _payloadTertunda;
    if (peta == null) return;
    _payloadTertunda = null;
    NavigasiNotifikasi.bukaDariPayload(peta);
  }

  static Future<void> tampilkanNotifikasiOs({
    required String judul,
    required String pesan,
    Map<String, dynamic>? data,
    int? id,
  }) async {
    if (!_adalahAndroid) return;
    try {
      await _kanal.invokeMethod('tampilkanNotifikasiOs', {
        'id': id ?? (DateTime.now().millisecondsSinceEpoch & 0x7fffffff),
        'judul': judul,
        'pesan': pesan,
        'payload': jsonEncode(data ?? const <String, dynamic>{}),
      });
    } catch (_) {
      // Fallback diam saat dijalankan di test environment tanpa engine Android.
    }
  }

  static Future<bool> mintaIzinKamera() async {
    if (!_adalahAndroid) return true;
    try {
      return (await _kanal.invokeMethod<bool>('mintaIzinKamera')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> mintaIzinNotifikasi() async {
    if (!_adalahAndroid) return true;
    try {
      return (await _kanal.invokeMethod<bool>('mintaIzinNotifikasi')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> bukaPengaturanAplikasi() async {
    if (!_adalahAndroid) return;
    try {
      await _kanal.invokeMethod('bukaPengaturanAplikasi');
    } catch (_) {}
  }
}
