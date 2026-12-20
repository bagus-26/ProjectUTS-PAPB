import 'package:flutter/material.dart';

import '../layanan/sesi_auth.dart';

/// Mengelola preferensi tema terang/gelap aplikasi dan menyimpannya ke [SesiAuth].
///
/// Bawaannya [ThemeMode.system] sehingga tampilan otomatis mengikuti tema
/// bawaan perangkat (HP). Pengguna tetap dapat memilih terang atau gelap
/// secara manual; pilihannya disimpan dan dipakai pada peluncuran berikutnya.
class PengelolaTema extends ChangeNotifier {
  PengelolaTema() : _mode = _parseMode(SesiAuth.modeTema);

  ThemeMode _mode;

  ThemeMode get mode => _mode;

  /// Apakah tema saat ini mengikuti pengaturan tema perangkat.
  bool get mengikutiSistem => _mode == ThemeMode.system;

  /// Status gelap yang sedang aktif. Pada [ThemeMode.system], nilai mengikuti
  /// kecerahan bawaan perangkat agar ikon dan sakelar di halaman Akun sesuai.
  bool get isGelap {
    if (_mode == ThemeMode.system) {
      return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;
    }
    return _mode == ThemeMode.dark;
  }

  /// Mengubah mode tema lalu menyimpannya. [ThemeMode.system] membuat aplikasi
  /// kembali mengikuti tema perangkat.
  Future<void> aturMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    await SesiAuth.simpanModeTema(_namaMode(mode));
  }

  /// Pintasan untuk sakelar dua status: pilih gelap atau terang secara manual.
  Future<void> aturModeGelap(bool gelap) =>
      aturMode(gelap ? ThemeMode.dark : ThemeMode.light);

  /// Kembali mengikuti tema bawaan perangkat.
  Future<void> ikutiSistem() => aturMode(ThemeMode.system);

  static String _namaMode(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    };
  }

  static ThemeMode _parseMode(String nilai) {
    return switch (nilai) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.system,
    };
  }
}
