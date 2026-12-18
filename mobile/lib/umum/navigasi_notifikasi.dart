import 'package:flutter/material.dart';

import '../halaman/halaman_bantuan.dart';
import '../halaman/halaman_detail_pesanan.dart';
import '../halaman/halaman_notifikasi.dart';
import '../halaman/halaman_promo.dart';
import '../layanan/layanan_api.dart';
import '../layanan/sesi_auth.dart';

/// Kunci Navigator global agar klik notifikasi OS Android bisa membuka layar tujuan.
final GlobalKey<NavigatorState> kunciNavigator = GlobalKey<NavigatorState>();

class NavigasiNotifikasi {
  NavigasiNotifikasi._();

  static void bukaDariPayload(Map<String, dynamic> data) {
    if (!SesiAuth.sudahMasuk) return;
    final navigator = kunciNavigator.currentState;
    if (navigator == null) return;

    final notifId = _parseInt(data['notifikasi_id']);
    if (notifId != null && notifId > 0) {
      LayananApi().tandaiSatuNotifikasiTerbaca(notifId).catchError((_) {});
    }

    final pesananId = _parseInt(data['pesanan_id']);
    final tipe = data['tipe']?.toString().trim().toLowerCase() ?? 'umum';

    if (pesananId != null && pesananId > 0) {
      navigator.push(
        MaterialPageRoute(
          builder: (_) => HalamanDetailPesanan(pesananId: pesananId),
        ),
      );
      return;
    }

    if (tipe == 'support') {
      navigator.push(MaterialPageRoute(builder: (_) => const HalamanBantuan()));
      return;
    }

    if (tipe == 'poin') {
      navigator.push(MaterialPageRoute(builder: (_) => const HalamanPromo()));
      return;
    }

    navigator.push(MaterialPageRoute(builder: (_) => const HalamanNotifikasi()));
  }

  static int? _parseInt(dynamic nilai) {
    if (nilai is int) return nilai;
    if (nilai is num) return nilai.toInt();
    return int.tryParse(nilai?.toString().trim() ?? '');
  }
}
