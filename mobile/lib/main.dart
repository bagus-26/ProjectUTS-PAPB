import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'halaman/halaman_splash.dart';
import 'layanan/cache_lokal.dart';
import 'layanan/layanan_api.dart';
import 'layanan/layanan_push.dart';
import 'layanan/sesi_auth.dart';
import 'pengelola/pengelola_auth.dart';
import 'pengelola/pengelola_keranjang.dart';
import 'pengelola/pengelola_notifikasi.dart';
import 'pengelola/pengelola_tema.dart';
import 'umum/bahasa.dart';
import 'umum/navigasi_notifikasi.dart';
import 'umum/notifikasi_atas.dart';
import 'umum/tema_warna.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SesiAuth.muat();
  await CacheLokal.inisialisasi();

  final api = LayananApi();
  final pengelolaAuth = PengelolaAuth();
  final pengelolaKeranjang = PengelolaKeranjang(api);
  final pengelolaNotifikasi = PengelolaNotifikasi(api);
  final pengelolaTema = PengelolaTema();
  await LayananPush.inisialisasi(pengelolaNotifikasi);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<PengelolaAuth>.value(
          value: pengelolaAuth,
        ),
        ChangeNotifierProvider<PengelolaKeranjang>.value(
          value: pengelolaKeranjang,
        ),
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
      navigatorKey: kunciNavigator,
      scaffoldMessengerKey: kunciScaffoldMessenger,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: Bahasa.daftarLocale,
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
          surface: TemaWarna.gelapPermukaan,
        ),
        scaffoldBackgroundColor: TemaWarna.gelapLatar,
        cardColor: TemaWarna.gelapKartu,
        dividerColor: TemaWarna.gelapGaris,
        appBarTheme: const AppBarTheme(
          backgroundColor: TemaWarna.gelapLatar,
          foregroundColor: TemaWarna.gelapTeksUtama,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: TemaWarna.gelapKartu,
          titleTextStyle: const TextStyle(
            color: TemaWarna.gelapTeksUtama,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          contentTextStyle: const TextStyle(
            color: TemaWarna.gelapTeksSekunder,
            fontSize: 14,
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: TemaWarna.gelapKartu,
          surfaceTintColor: Colors.transparent,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: TemaWarna.gelapInput,
          hintStyle: const TextStyle(color: TemaWarna.gelapTeksSekunder),
          labelStyle: const TextStyle(color: TemaWarna.gelapTeksSekunder),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: TemaWarna.gelapGaris),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: TemaWarna.gelapGaris),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: TemaWarna.gelapAksenCokelat,
              width: 1.5,
            ),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: TemaWarna.gelapInput,
          selectedColor: TemaWarna.cokelatUtama,
          labelStyle: const TextStyle(color: TemaWarna.gelapTeksUtama),
          side: const BorderSide(color: TemaWarna.gelapGaris),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: TemaWarna.cokelatUtama,
            foregroundColor: Colors.white,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: TemaWarna.gelapAksenCokelat,
            side: const BorderSide(color: TemaWarna.gelapGaris),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: TemaWarna.gelapAksenCokelat,
          ),
        ),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: TemaWarna.gelapKartu,
          contentTextStyle: TextStyle(color: TemaWarna.gelapTeksUtama),
        ),
      ),
      home: const HalamanSplash(),
    );
  }
}
