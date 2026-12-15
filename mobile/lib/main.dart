import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'halaman/halaman_splash.dart';
import 'layanan/layanan_api.dart';
import 'layanan/layanan_push.dart';
import 'layanan/sesi_auth.dart';
import 'pengelola/pengelola_notifikasi.dart';
import 'pengelola/pengelola_tema.dart';
import 'umum/notifikasi_atas.dart';
import 'umum/tema_warna.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SesiAuth.muat();

  final pengelolaNotifikasi = PengelolaNotifikasi(LayananApi());
  final pengelolaTema = PengelolaTema();
  await LayananPush.inisialisasi(pengelolaNotifikasi);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<PengelolaNotifikasi>.value(
          value: pengelolaNotifikasi,
        ),
        ChangeNotifierProvider<PengelolaTema>.value(
          value: pengelolaTema,
        ),
      ],
      child: const AplikasiMakanYuk(),
    ),
  );
}

/// Aplikasi MakanYuk! — Toko Makanan & Minuman Siap Saji (Kelompok 1).
class AplikasiMakanYuk extends StatelessWidget {
  const AplikasiMakanYuk({super.key});

  @override
  Widget build(BuildContext context) {
    final modeTema = context.watch<PengelolaTema>().mode;

    return MaterialApp(
      title: 'MakanYuk!',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: kunciScaffoldMessenger,
      themeMode: modeTema,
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
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: TemaWarna.cokelatUtama,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF161311),
        cardColor: const Color(0xFF211C19),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF161311),
          foregroundColor: Color(0xFFF5ECE3),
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
