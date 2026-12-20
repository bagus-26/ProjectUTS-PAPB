import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../layanan/layanan_lokasi.dart';
import '../layanan/sesi_auth.dart';
import '../pengelola/pengelola_auth.dart';
import '../umum/tema_warna.dart';
import '../widget/dekorasi_autentikasi.dart';
import 'halaman_login.dart';
import 'halaman_menu_favorit.dart';
import 'halaman_onboarding.dart';
import 'halaman_utama.dart';

/// Halaman Splash Screen 1 sesuai desain MakanYuk!.
class HalamanSplash extends StatefulWidget {
  /// Memungkinkan pengujian widget mengatur jeda atau melewati navigasi otomatis.
  final Duration jedaNavigasi;

  const HalamanSplash({
    super.key,
    this.jedaNavigasi = const Duration(milliseconds: 1600),
  });

  @override
  State<HalamanSplash> createState() => _HalamanSplashState();
}

class _HalamanSplashState extends State<HalamanSplash>
    with SingleTickerProviderStateMixin {
  Timer? _timerNavigasi;
  late final AnimationController _animasi = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  )..forward();

  late final Animation<double> _opasitas = CurvedAnimation(
    parent: _animasi,
    curve: Curves.easeOut,
  );

  @override
  void initState() {
    super.initState();
    _timerNavigasi = Timer(widget.jedaNavigasi, _lanjut);

    // Izin lokasi diminta sekali saat aplikasi pertama kali dibuka. Penolakan
    // tidak menghalangi alur; pengguna tetap dapat memilih alamat manual.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(LayananLokasi.mintaIzinAwal());
    });
  }

  Future<void> _lanjut() async {
    if (!mounted) return;

    if (!SesiAuth.sudahMasuk) {
      _buka(
        SesiAuth.sudahOnboarding
            ? const HalamanLogin()
            : const HalamanOnboarding(),
      );
      return;
    }

    try {
      final pengguna = await LayananApi().ambilProfilAkun();
      if (mounted) {
        try {
          await context.read<PengelolaAuth>().perbaruiPengguna(pengguna);
        } on ProviderNotFoundException {
          await SesiAuth.perbaruiPengguna(pengguna);
        }
      } else {
        await SesiAuth.perbaruiPengguna(pengguna);
      }
      if (!mounted) return;
      _buka(const HalamanUtama());
    } on GalatApi catch (galat) {
      if (galat.kodeStatus == 401) {
        if (mounted) {
          try {
            FavoritLokal.bersihkan();
            await context.read<PengelolaAuth>().keluar();
          } on ProviderNotFoundException {
            FavoritLokal.bersihkan();
            await SesiAuth.hapus();
          }
        } else {
          FavoritLokal.bersihkan();
          await SesiAuth.hapus();
        }
        if (!mounted) return;
        _buka(
          SesiAuth.sudahOnboarding
              ? const HalamanLogin()
              : const HalamanOnboarding(),
        );
        return;
      }

      // Server tidak terjangkau: sesi lokal tetap dipakai, galat tampil
      // di halaman yang membutuhkan data.
      if (!mounted) return;
      _buka(const HalamanUtama());
    } catch (_) {
      if (!mounted) return;
      _buka(const HalamanUtama());
    }
  }

  void _buka(Widget halaman) {
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute<void>(builder: (_) => halaman));
  }

  @override
  void dispose() {
    _timerNavigasi?.cancel();
    _animasi.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaWarna.isGelap(context)
          ? TemaWarna.gelapLatar
          : Colors.white,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final lebar = constraints.maxWidth;
          final tinggi = constraints.maxHeight;
          final lebarLogo = (lebar * 0.56).clamp(180.0, 260.0);
          final lebarMangkuk = (lebar * 0.94).clamp(290.0, 480.0);
          final kiriMangkuk = lebar * 0.105;

          return LatarOrnamenAutentikasi(
            tampilkanBlobBawahKiri: true,
            child: FadeTransition(
              opacity: _opasitas,
              child: Stack(
                children: [
                  Positioned(
                    left: kiriMangkuk,
                    bottom: 0,
                    child: IgnorePointer(
                      child: Image.asset(
                        'assets/images/nasi_goreng_splash.png',
                        width: lebarMangkuk,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                  const Positioned.fill(child: DekorasiBlobCaramelDepan()),
                  Positioned(
                    top: tinggi * 0.29,
                    left: 0,
                    right: 0,
                    child: Center(child: LogoMakanYuk(lebar: lebarLogo)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
