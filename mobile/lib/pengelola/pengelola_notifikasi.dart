import 'package:flutter/foundation.dart';

import '../layanan/layanan_api.dart';

/// Status notifikasi bersama antar halaman (lonceng Home dan daftar notifikasi).
class PengelolaNotifikasi extends ChangeNotifier {
  PengelolaNotifikasi(this._api);

  final LayananApi _api;

  int _jumlahBelumDibaca = 0;

  int get jumlahBelumDibaca => _jumlahBelumDibaca;

  /// Menyegarkan jumlah dari server; gagal jaringan tidak mengosongkan lencana.
  Future<void> segarkan() async {
    try {
      final daftar = await _api.ambilNotifikasi();
      _jumlahBelumDibaca = daftar.jumlahBelumDibaca;
      notifyListeners();
    } catch (_) {
      // Lencana lama tetap dipakai sampai server bisa dihubungi.
    }
  }

  /// Dipanggil setelah halaman notifikasi menandai semuanya terbaca.
  void tandaiTerbaca() {
    if (_jumlahBelumDibaca == 0) return;
    _jumlahBelumDibaca = 0;
    notifyListeners();
  }
}
