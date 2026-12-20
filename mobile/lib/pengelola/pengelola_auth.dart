import 'package:flutter/foundation.dart';

import '../layanan/sesi_auth.dart';
import '../model/pengguna.dart';

/// Alias penamaan standar audit UAS untuk Provider autentikasi.
typedef AuthProvider = PengelolaAuth;

/// Pengelola state autentikasi & sesi akun pelanggan berbasis [ChangeNotifier]
/// untuk arsitektur `Provider` (`FR-MOB-02`).
class PengelolaAuth extends ChangeNotifier {
  PengelolaAuth() {
    _token = SesiAuth.token;
    _pengguna = SesiAuth.pengguna;
  }

  String? _token;
  Pengguna? _pengguna;
  bool _sedangMemuat = false;

  String? get token => _token;
  Pengguna? get pengguna => _pengguna;
  bool get sudahMasuk => _token != null && _token!.isNotEmpty;
  bool get sedangMemuat => _sedangMemuat;

  Future<void> muatDariSesi() async {
    _sedangMemuat = true;
    notifyListeners();

    await SesiAuth.muat();
    _token = SesiAuth.token;
    _pengguna = SesiAuth.pengguna;
    _sedangMemuat = false;
    notifyListeners();
  }

  void sinkronDariSesi() {
    _token = SesiAuth.token;
    _pengguna = SesiAuth.pengguna;
    notifyListeners();
  }

  Future<void> simpanSesi({
    required String tokenBaru,
    required Pengguna penggunaBaru,
  }) async {
    await SesiAuth.simpan(
      tokenBaru: tokenBaru,
      penggunaBaru: penggunaBaru,
    );
    _token = tokenBaru;
    _pengguna = penggunaBaru;
    notifyListeners();
  }

  Future<void> perbaruiPengguna(Pengguna penggunaBaru) async {
    await SesiAuth.perbaruiPengguna(penggunaBaru);
    _pengguna = penggunaBaru;
    notifyListeners();
  }

  Future<void> keluar() async {
    await SesiAuth.hapus();
    _token = null;
    _pengguna = null;
    notifyListeners();
  }
}
