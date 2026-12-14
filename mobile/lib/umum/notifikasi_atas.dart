import 'dart:async';

import 'package:flutter/material.dart';

import 'tema_warna.dart';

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

  _timerNotifikasi?.cancel();
  messenger.hideCurrentMaterialBanner();
  messenger.showMaterialBanner(
    MaterialBanner(
      backgroundColor: Colors.white,
      elevation: 4,
      leading: const CircleAvatar(
        backgroundColor: TemaWarna.kremLembut,
        child: Icon(
          Icons.notifications_active_rounded,
          color: TemaWarna.cokelatUtama,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            judul,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: TemaWarna.teksUtama,
            ),
          ),
          if (pesan.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              pesan,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: TemaWarna.teksSekunder,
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
          child: const Text('Tutup'),
        ),
      ],
    ),
  );

  _timerNotifikasi = Timer(
    const Duration(seconds: 6),
    () => kunciScaffoldMessenger.currentState?.hideCurrentMaterialBanner(),
  );
}
