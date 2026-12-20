import 'dart:async';

import 'package:flutter/material.dart';

import '../layanan/layanan_perangkat.dart';
import 'bahasa.dart';

/// Kunci ScaffoldMessenger global dipertahankan agar konfigurasi MaterialApp tetap kompatibel.
final GlobalKey<ScaffoldMessengerState> kunciScaffoldMessenger =
    GlobalKey<ScaffoldMessengerState>();

/// Mengirim notifikasi ke bilah sistem OS Android (di luar aplikasi),
/// menggantikan banner mengambang di dalam layar.
void tampilkanNotifikasiAtas(
  String judul,
  String pesan, {
  Map<String, dynamic>? data,
  int? id,
}) {
  unawaited(
    LayananPerangkat.tampilkanNotifikasiOs(
      judul: Bahasa.t(judul),
      pesan: Bahasa.t(pesan),
      data: data,
      id: id,
    ),
  );
}
