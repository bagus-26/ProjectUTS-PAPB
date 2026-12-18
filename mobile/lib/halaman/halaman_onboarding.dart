import 'package:flutter/material.dart';

import '../layanan/sesi_auth.dart';
import '../umum/tema_warna.dart';
import '../widget/dekorasi_autentikasi.dart';
import 'halaman_login.dart';
import '../umum/bahasa.dart';

class _DataSlideOnboarding {
  final String judul;
  final String subjudul;
  final String gambarAsset;

  const _DataSlideOnboarding({
    required this.judul,
    required this.subjudul,
    required this.gambarAsset,
  });
}

/// Halaman OnBoarding 1 & OnBoarding 2 sesuai desain MakanYuk!.
class HalamanOnboarding extends StatefulWidget {
  final int halamanAwal;

  const HalamanOnboarding({super.key, this.halamanAwal = 0});

  @override
  State<HalamanOnboarding> createState() => _HalamanOnboardingState();
}

class _HalamanOnboardingState extends State<HalamanOnboarding> {
  static const List<_DataSlideOnboarding> _slides = [
    _DataSlideOnboarding(
      judul: 'Pesan Makanan\nJadi Lebih Mudah!',
      subjudul:
          'Nikmati berbagai menu\nlezat favoritmu dalam\nsatu aplikasi.',
      gambarAsset: 'assets/images/onboarding_food_1.png',
    ),
    _DataSlideOnboarding(
      judul: 'Pengantaran\nCepat & Aman!',
      subjudul: 'Pesananmu akan segera\ndiantar hingga ke tujuan.',
      gambarAsset: 'assets/images/onboarding_courier_2.png',
    ),
  ];

  late final PageController _pageController;
  late int _indeksHalaman;

  @override
  void initState() {
    super.initState();
    _indeksHalaman = widget.halamanAwal.clamp(0, _slides.length - 1);
    _pageController = PageController(initialPage: _indeksHalaman);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _lanjut() async {
    if (_indeksHalaman < _slides.length - 1) {
      _pageController.animateToPage(
        _indeksHalaman + 1,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    await SesiAuth.tandaiSudahOnboarding();
    if (!mounted) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const HalamanLogin()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaWarna.isGelap(context)
          ? TemaWarna.gelapLatar
          : Colors.white,
      body: LatarOrnamenAutentikasi(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                children: [
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _slides.length,
                      onPageChanged: (indeks) {
                        setState(() => _indeksHalaman = indeks);
                      },
                      itemBuilder: (context, indeks) {
                        final slide = _slides[indeks];
                        return _bangunSlide(context, slide, indeks);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 22),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_slides.length, (index) {
                        final aktif = index == _indeksHalaman;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 5),
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: aktif
                                ? TemaAutentikasi.cokelatBlob
                                : TemaAutentikasi.cokelatDotMuda,
                          ),
                        );
                      }),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(30, 0, 30, 28),
                    child: TombolPilCokelat(
                      teks: 'Lanjut',
                      onPressed: _lanjut,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bangunSlide(
    BuildContext context,
    _DataSlideOnboarding slide,
    int indeks,
  ) {
    final tinggiLayar = MediaQuery.of(context).size.height;
    final jarakAtas = (tinggiLayar * 0.11).clamp(56.0, 108.0);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        children: [
          SizedBox(height: jarakAtas),
          Teks(
            slide.judul,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TemaAutentikasi.fontFamily,
              fontSize: 23.5,
              height: 1.25,
              fontWeight: FontWeight.w700,
              color: TemaWarna.teksJudul(context),
            ),
          ),
          const SizedBox(height: 10),
          Teks(
            slide.subjudul,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TemaAutentikasi.fontFamily,
              fontSize: 13,
              height: 1.45,
              fontWeight: FontWeight.w400,
              color: TemaWarna.isGelap(context)
                  ? TemaWarna.gelapTeksSekunder
                  : TemaAutentikasi.teksSubjudul,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: indeks == 0 ? 8 : 0,
                vertical: 6,
              ),
              child: Image.asset(
                slide.gambarAsset,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.fastfood_rounded,
                  size: 120,
                  color: TemaAutentikasi.cokelatBlob,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
