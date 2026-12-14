import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'halaman/halaman_splash.dart';
import 'layanan/layanan_api.dart';
import 'layanan/layanan_push.dart';
import 'layanan/sesi_auth.dart';
import 'pengelola/pengelola_notifikasi.dart';
import 'umum/notifikasi_atas.dart';
import 'umum/tema_warna.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SesiAuth.muat();

  final pengelolaNotifikasi = PengelolaNotifikasi(LayananApi());
  await LayananPush.inisialisasi(pengelolaNotifikasi);

  runApp(
    ChangeNotifierProvider<PengelolaNotifikasi>.value(
      value: pengelolaNotifikasi,
      child: const AplikasiMakanYuk(),
    ),
  );
}

/// Aplikasi MakanYuk! — Toko Makanan & Minuman Siap Saji (Kelompok 1).
class AplikasiMakanYuk extends StatelessWidget {
  const AplikasiMakanYuk({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MakanYuk!',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: kunciScaffoldMessenger,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: TemaWarna.cokelatUtama),
        scaffoldBackgroundColor: TemaWarna.latarKrem,
        appBarTheme: const AppBarTheme(
          backgroundColor: TemaWarna.latarKrem,
          foregroundColor: TemaWarna.teksUtama,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
        ),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
      ),
      home: const HalamanSplash(),
    );
  }
}
