import 'package:flutter/material.dart';

import '../layanan/sesi_auth.dart';

/// Mengelola preferensi tema terang/gelap aplikasi dan menyimpannya ke [SesiAuth].
class PengelolaTema extends ChangeNotifier {
  PengelolaTema() : _mode = _parseMode(SesiAuth.modeTema);

  ThemeMode _mode;

  ThemeMode get mode => _mode;

  /// Status gelap yang sedang aktif. Pada [ThemeMode.system], nilai mengikuti
  /// kecerahan bawaan perangkat agar ikon dan sakelar di halaman Akun sesuai.
  bool get isGelap {
    if (_mode == ThemeMode.system) {
      return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;
    }
    return _mode == ThemeMode.dark;
  }

  Future<void> aturModeGelap(bool gelap) async {
    _mode = gelap ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    await SesiAuth.simpanModeTema(gelap ? 'dark' : 'light');
  }

  static ThemeMode _parseMode(String nilai) {
    return switch (nilai) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.system,
    };
  }
}
