import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../model/pengguna.dart';
import 'layanan_push.dart';

/// Sesi login yang disimpan terenkripsi di perangkat.
class SesiAuth {
  SesiAuth._();

  static const FlutterSecureStorage _penyimpanan = FlutterSecureStorage();
  static const String _kunciToken = 'token_api';
  static const String _kunciPengguna = 'pengguna';

  static String? token;
  static Pengguna? pengguna;

  static bool get sudahMasuk => token != null && token!.isNotEmpty;

  static Future<void> muat() async {
    try {
      token = await _penyimpanan.read(key: _kunciToken);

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

    token = null;
    pengguna = null;

    await _penyimpanan.delete(key: _kunciToken);
    await _penyimpanan.delete(key: _kunciPengguna);
  }
}
