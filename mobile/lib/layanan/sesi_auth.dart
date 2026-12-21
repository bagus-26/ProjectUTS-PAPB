import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../model/pengguna.dart';
import 'cache_lokal.dart';
import 'layanan_push.dart';

/// Sesi login yang disimpan terenkripsi di perangkat.
class SesiAuth {
  SesiAuth._();

  static const FlutterSecureStorage _penyimpanan = FlutterSecureStorage();
  static const String _kunciToken = 'token_api';
  static const String _kunciPengguna = 'pengguna';
  static const String _kunciOnboarding = 'sudah_onboarding';
  static const String _kunciModeTema = 'mode_tema';

  static String? token;
  static Pengguna? pengguna;
  static bool sudahOnboarding = false;

  /// Default mengikuti tema sistem perangkat sampai pengguna memilih manual.
  static String modeTema = 'system';

  static bool get sudahMasuk => token != null && token!.isNotEmpty;

  static Future<void> muat() async {
    try {
      token = await _penyimpanan.read(key: _kunciToken);
      sudahOnboarding = (await _penyimpanan.read(key: _kunciOnboarding)) == '1';
      modeTema = (await _penyimpanan.read(key: _kunciModeTema)) ?? 'system';

      final isi = await _penyimpanan.read(key: _kunciPengguna);
      if (isi != null) {
        final data = jsonDecode(isi);
        if (data is Map<String, dynamic>) {
          pengguna = Pengguna.fromJson(data);
        }
      }
    } catch (_) {
      // Data lokal rusak atau keychain tidak tersedia: mulai dari login.
      token = null;
      pengguna = null;
      modeTema = 'system';
    }
  }

  static Future<void> tandaiSudahOnboarding() async {
    sudahOnboarding = true;
    try {
      await _penyimpanan.write(key: _kunciOnboarding, value: '1');
    } catch (_) {
      // Abaikan jika penyimpanan aman tidak tersedia saat pengujian widget.
    }
  }

  static Future<void> simpanModeTema(String mode) async {
    modeTema = mode;
    try {
      await _penyimpanan.write(key: _kunciModeTema, value: mode);
    } catch (_) {
      // Abaikan jika penyimpanan aman tidak tersedia saat pengujian widget.
    }
  }

  static Future<void> simpan({
    required String tokenBaru,
    required Pengguna penggunaBaru,
  }) async {
    token = tokenBaru;
    pengguna = penggunaBaru;

    await _penyimpanan.write(key: _kunciToken, value: tokenBaru);
    await perbaruiPengguna(penggunaBaru);

    // Token push didaftarkan setelah sesi tersimpan; kegagalan tidak
    // menggagalkan login.
    unawaited(LayananPush.daftarkanSekarang());
  }

  static Future<void> perbaruiPengguna(Pengguna penggunaBaru) async {
    pengguna = penggunaBaru;

    await _penyimpanan.write(
      key: _kunciPengguna,
      value: jsonEncode(penggunaBaru.toJson()),
    );
  }

  static Future<void> hapus() async {
    // Hapus token push selagi bearer token masih ada.
    await LayananPush.lupakanToken();
    await CacheLokal.hapusCachePengguna();

    token = null;
    pengguna = null;

    await _penyimpanan.delete(key: _kunciToken);
    await _penyimpanan.delete(key: _kunciPengguna);
  }
}
