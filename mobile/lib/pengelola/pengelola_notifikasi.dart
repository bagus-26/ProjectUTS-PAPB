import 'dart:async';

import 'package:flutter/foundation.dart';

import '../layanan/layanan_api.dart';
import '../layanan/layanan_perangkat.dart';
import '../layanan/sesi_auth.dart';
import '../umum/bahasa.dart';

/// Status notifikasi bersama antar halaman + sinkronisasi notifikasi OS Android.
class PengelolaNotifikasi extends ChangeNotifier {
  PengelolaNotifikasi(this._api);

  final LayananApi _api;

  int _jumlahBelumDibaca = 0;
  int _idTertinggiDiketahui = 0;
  bool _sudahInisialisasi = false;
  final Set<int> _sudahTampilOs = <int>{};

  int get jumlahBelumDibaca => _jumlahBelumDibaca;

  void tandaiSudahTampilOs(int id) {
    _sudahTampilOs.add(id);
    if (id > _idTertinggiDiketahui) {
      _idTertinggiDiketahui = id;
    }
  }

  /// Menyegarkan jumlah dari server & menampilkan notifikasi OS untuk notif baru.
  Future<void> segarkan({bool tampilkanPushBaru = true}) async {
    if (!SesiAuth.sudahMasuk) return;

    try {
      final daftar = await _api.ambilNotifikasi();
      _jumlahBelumDibaca = daftar.jumlahBelumDibaca;

      int maxId = _idTertinggiDiketahui;
      for (final item in daftar.items) {
        if (item.id > maxId) maxId = item.id;
      }

      if (_sudahInisialisasi && tampilkanPushBaru) {
        final baru = daftar.items
            .where(
              (item) =>
                  item.id > _idTertinggiDiketahui &&
                  !item.sudahDibaca &&
                  !_sudahTampilOs.contains(item.id),
            )
            .toList()
          ..sort((a, b) => a.id.compareTo(b.id));

        for (final item in baru) {
          _sudahTampilOs.add(item.id);
          unawaited(
            LayananPerangkat.tampilkanNotifikasiOs(
              id: item.id,
              judul: Bahasa.t(item.judul),
              pesan: Bahasa.t(item.pesan),
              data: <String, dynamic>{
                'notifikasi_id': item.id.toString(),
                'tipe': item.tipe,
                if (item.pesananId != null)
                  'pesanan_id': item.pesananId.toString(),
              },
            ),
          );
        }
      }

      _idTertinggiDiketahui = maxId;
      _sudahInisialisasi = true;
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
