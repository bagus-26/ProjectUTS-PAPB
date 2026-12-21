import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../layanan/galat_api.dart';
import '../umum/tema_warna.dart';
import 'bahasa.dart';

int _angkaInt(dynamic nilai) {
  if (nilai is int) return nilai;
  if (nilai is num) return nilai.toInt();
  return int.tryParse(nilai?.toString() ?? '') ?? 0;
}

/// Pesan galat yang ditampilkan pengguna: validasi 422 dipecah per kolom,
/// 409 `toko_tutup` menampilkan jam operasional dari server, dan
/// 409 `stok_kurang` menghitung selisih `diminta - tersedia` (PRD Bagian 7.3).
String pesanGalat(GalatApi g) {
  if (g.jenis == JenisGalat.validasi &&
      g.errors != null &&
      g.errors!.isNotEmpty) {
    final rincian = g.errors!.values.expand((baris) => baris).join('\n');
    if (rincian.isNotEmpty) return rincian;
  }

  if (g.jenis == JenisGalat.bentrok && g.data?['alasan'] == 'toko_tutup') {
    final buka = g.data?['jam_buka']?.toString() ?? '08:00';
    final tutup = g.data?['jam_tutup']?.toString() ?? '22:00';
    return 'Toko sedang tutup. Pesanan hanya diproses pukul $buka – $tutup WIB.';
  }

  if (g.jenis == JenisGalat.bentrok && g.data?['alasan'] == 'stok_kurang') {
    final daftar = g.data?['item_kurang'];
    if (daftar is List && daftar.isNotEmpty) {
      final rincian = <String>[];
      int totalKekurangan = 0;

      for (final mentah in daftar) {
        if (mentah is! Map) continue;
        final nama = mentah['nama']?.toString().trim();
        final labelNama = (nama == null || nama.isEmpty) ? 'Menu' : nama;
        final diminta = _angkaInt(mentah['diminta']);
        final tersedia = math.max(0, _angkaInt(mentah['tersedia']));
        final kurangServer = _angkaInt(mentah['kurang']);
        final kekurangan = kurangServer > 0
            ? kurangServer
            : math.max(1, diminta - tersedia);
        totalKekurangan += kekurangan;

        if (daftar.length == 1) {
          if (tersedia <= 0) {
            return 'Stok $labelNama sedang habis (kekurangan $kekurangan item).';
          }
          return 'Stok $labelNama tidak mencukupi. Tersedia $tersedia item, '
              'dipesan $diminta item (kekurangan $kekurangan item).';
        }
        rincian.add('$labelNama (kurang $kekurangan)');
      }

      if (rincian.isNotEmpty) {
        final totalTampil = totalKekurangan > 0
            ? totalKekurangan
            : _angkaInt(g.data?['total_kurang']);
        return 'Stok tidak mencukupi, kekurangan $totalTampil item: '
            '${rincian.join(', ')}.';
      }
    }
  }

  return g.pesan;
}

/// Tampilkan galat sebagai SnackBar merah konsisten di seluruh aplikasi.
void tampilkanGalat(BuildContext context, GalatApi g) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        dismissDirection: DismissDirection.horizontal,
        backgroundColor: TemaWarna.merahHabis,
        duration: const Duration(seconds: 4),
        showCloseIcon: true,
        closeIconColor: Colors.white,
        content: Teks(pesanGalat(g)),
      ),
    );
}
