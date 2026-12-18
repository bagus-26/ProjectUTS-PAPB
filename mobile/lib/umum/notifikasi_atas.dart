import 'dart:async';

import 'package:flutter/material.dart';

import 'tema_warna.dart';
import 'bahasa.dart';

/// Kunci ScaffoldMessenger global agar notifikasi dapat tampil dari mana saja,
/// termasuk dari handler Firebase yang tidak punya BuildContext.
final GlobalKey<ScaffoldMessengerState> kunciScaffoldMessenger =
    GlobalKey<ScaffoldMessengerState>();

Timer? _timerNotifikasi;

/// Menampilkan notifikasi ringkas di bagian atas layar (MaterialBanner),
/// bukan SnackBar di bawah, supaya mudah dibaca saat memesan.
void tampilkanNotifikasiAtas(String judul, String pesan) {
  final messenger = kunciScaffoldMessenger.currentState;
  if (messenger == null) return;
  final ctx = kunciScaffoldMessenger.currentContext;
  final warnaLatar =
      ctx != null ? TemaWarna.latarKartu(ctx) : TemaWarna.latarPutih;
  final warnaAksenLembut =
      ctx != null ? TemaWarna.latarAksenLembut(ctx) : TemaWarna.kremLembut;
  final warnaUtama =
      ctx != null ? TemaWarna.aksenUtama(ctx) : TemaWarna.cokelatUtama;
  final warnaTeks = ctx != null ? TemaWarna.teksIsi(ctx) : TemaWarna.teksUtama;
  final warnaSub =
      ctx != null ? TemaWarna.teksRedup(ctx) : TemaWarna.teksSekunder;

  _timerNotifikasi?.cancel();
  messenger.hideCurrentMaterialBanner();
  messenger.showMaterialBanner(
    MaterialBanner(
      backgroundColor: warnaLatar,
      elevation: 4,
      leading: CircleAvatar(
        backgroundColor: warnaAksenLembut,
        child: Icon(
          Icons.notifications_active_rounded,
          color: warnaUtama,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Teks(
            judul,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: warnaTeks,
            ),
          ),
          if (pesan.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Teks(
              pesan,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: warnaSub,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            _timerNotifikasi?.cancel();
            kunciScaffoldMessenger.currentState?.hideCurrentMaterialBanner();
          },
          child: const Teks('Tutup'),
        ),
      ],
    ),
  );

  _timerNotifikasi = Timer(
    const Duration(seconds: 6),
    () => kunciScaffoldMessenger.currentState?.hideCurrentMaterialBanner(),
  );
}
