import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../umum/tema_warna.dart';
import '../umum/bahasa.dart';

/// Palet warna dan konstanta tipografi untuk Splash, Onboarding, Login,
/// dan Daftar Akun sesuai desain MakanYuk!.
class TemaAutentikasi {
  TemaAutentikasi._();

  static const Color cokelatBlob = Color(0xFF6E432A);
  static const Color cokelatTeks = Color(0xFF5D3419);
  static const Color cokelatCaramel = Color(0xFF8D4618);
  static const Color cokelatDotMuda = Color(0xFFD4B79C);
  static const Color teksSubjudul = Color(0xFF6F5749);
  static const Color teksPlaceholder = Color(0xFF7D6B61);
  static const Color garisPemisah = Color(0xFFD5CCC6);
  static const Color merahGalat = Color(0xFFD32F2F);

  static const String fontFamily = 'Poppins';
}

/// Membungkus layar autentikasi / onboarding dengan latar putih bersih,
/// status bar ikon gelap, serta ornamen blob cokelat di pojok kanan atas
/// (dan opsional di pojok kiri bawah untuk splash screen).
class LatarOrnamenAutentikasi extends StatelessWidget {
  final Widget child;
  final bool tampilkanBlobBawahKiri;

  const LatarOrnamenAutentikasi({
    super.key,
    required this.child,
    this.tampilkanBlobBawahKiri = false,
  });

  @override
  Widget build(BuildContext context) {
    final gelap = TemaWarna.isGelap(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: gelap ? Brightness.light : Brightness.dark,
        statusBarBrightness: gelap ? Brightness.dark : Brightness.light,
      ),
      child: Container(
        color: gelap ? TemaWarna.gelapLatar : Colors.white,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _PelukisBlobAutentikasi(
                    tampilkanBlobBawahKiri: tampilkanBlobBawahKiri,
                  ),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

/// Ornamen blob karamel di pojok kiri bawah yang menutupi tepi kiri bawah
/// mangkuk pada Splash Screen 1 agar kurva terlihat mulus seperti desain.
class DekorasiBlobCaramelDepan extends StatelessWidget {
  const DekorasiBlobCaramelDepan({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _PelukisBlobCaramelDepan(),
      ),
    );
  }
}

class _PelukisBlobCaramelDepan extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final tinggiAreaBawah = (w * 0.90).clamp(260.0, h * 0.46);
    final awalCaramel = h - (tinggiAreaBawah * 0.36);

    final pathKiriCaramel = Path()
      ..moveTo(0, awalCaramel)
      ..cubicTo(
        w * 0.14,
        awalCaramel + (h - awalCaramel) * 0.03,
        w * 0.27,
        awalCaramel + (h - awalCaramel) * 0.36,
        w * 0.34,
        h,
      )
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      pathKiriCaramel,
      Paint()
        ..color = TemaAutentikasi.cokelatCaramel
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PelukisBlobAutentikasi extends CustomPainter {
  final bool tampilkanBlobBawahKiri;

  const _PelukisBlobAutentikasi({required this.tampilkanBlobBawahKiri});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Blob cokelat tua di kanan atas (seragam pada ke-5 layar desain).
    final tinggiBlobAtas = (w * 0.305).clamp(100.0, 175.0);
    final pathAtas = Path()
      ..moveTo(w * 0.39, 0)
      ..cubicTo(
        w * 0.398,
        tinggiBlobAtas * 0.52,
        w * 0.505,
        tinggiBlobAtas * 0.62,
        w * 0.665,
        tinggiBlobAtas * 0.64,
      )
      ..cubicTo(
        w * 0.79,
        tinggiBlobAtas * 0.66,
        w * 0.865,
        tinggiBlobAtas * 0.79,
        w,
        tinggiBlobAtas,
      )
      ..lineTo(w, 0)
      ..close();

    canvas.drawPath(
      pathAtas,
      Paint()
        ..color = TemaAutentikasi.cokelatBlob
        ..style = PaintingStyle.fill,
    );

    if (!tampilkanBlobBawahKiri) return;

    // 2. Blob berlapis di kiri bawah (khusus Splash screen 1).
    final tinggiAreaBawah = (w * 0.90).clamp(260.0, h * 0.46);
    final atasBlob = h - tinggiAreaBawah;

    final pathKiriTua = Path()
      ..moveTo(0, atasBlob)
      ..cubicTo(
        w * 0.16,
        atasBlob + tinggiAreaBawah * 0.08,
        w * 0.27,
        atasBlob + tinggiAreaBawah * 0.21,
        w * 0.24,
        atasBlob + tinggiAreaBawah * 0.32,
      )
      ..cubicTo(
        w * 0.21,
        atasBlob + tinggiAreaBawah * 0.41,
        w * 0.10,
        atasBlob + tinggiAreaBawah * 0.45,
        w * 0.14,
        atasBlob + tinggiAreaBawah * 0.55,
      )
      ..cubicTo(
        w * 0.18,
        atasBlob + tinggiAreaBawah * 0.65,
        w * 0.31,
        atasBlob + tinggiAreaBawah * 0.74,
        w * 0.33,
        h,
      )
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      pathKiriTua,
      Paint()
        ..color = TemaAutentikasi.cokelatBlob
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _PelukisBlobAutentikasi oldDelegate) =>
      oldDelegate.tampilkanBlobBawahKiri != tampilkanBlobBawahKiri;
}

/// Logo grafis MakanYuk! sesuai aset desain resmi.
class LogoMakanYuk extends StatelessWidget {
  final double lebar;

  const LogoMakanYuk({super.key, required this.lebar});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/logo_makan_yuk.png',
      width: lebar,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Container(
        width: lebar * 0.52,
        height: lebar * 0.52,
        decoration: const BoxDecoration(
          color: TemaAutentikasi.cokelatBlob,
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.restaurant_rounded,
          color: Colors.white,
          size: 48,
        ),
      ),
    );
  }
}

/// Tombol kembali panah kiri pada pojok kiri atas Login & Daftar Akun.
class TombolKembaliAuth extends StatelessWidget {
  final VoidCallback onPressed;

  const TombolKembaliAuth({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: Bahasa.t('Kembali'),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(24),
          child: Tooltip(
            message: Bahasa.t('Kembali'),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(
                Icons.arrow_back_rounded,
                size: 24,
                color: TemaWarna.isGelap(context)
                    ? TemaWarna.gelapTeksUtama
                    : TemaAutentikasi.cokelatBlob,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kolom input berbentuk kapsul (pill) dengan garis tepi cokelat, ikon solid,
/// dukungan sembunyikan password, dan pesan galat validasi di bawahnya.
class InputPilAutentikasi extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final IconData ikon;
  final bool isPassword;
  final bool sembunyikanTeks;
  final VoidCallback? saatToggleSembunyi;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? pesanGalat;

  const InputPilAutentikasi({
    super.key,
    required this.controller,
    required this.hintText,
    required this.ikon,
    this.isPassword = false,
    this.sembunyikanTeks = false,
    this.saatToggleSembunyi,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
    this.onSubmitted,
    this.pesanGalat,
  });

  @override
  Widget build(BuildContext context) {
    final gelap = TemaWarna.isGelap(context);
    final adaGalat = pesanGalat != null && pesanGalat!.isNotEmpty;
    final warnaGaris = adaGalat
        ? TemaAutentikasi.merahGalat
        : (gelap ? TemaWarna.gelapGaris : TemaAutentikasi.cokelatBlob);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            color: gelap ? TemaWarna.gelapInput : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: warnaGaris, width: 1.25),
          ),
          alignment: Alignment.center,
          child: TextField(
            controller: controller,
            obscureText: isPassword && sembunyikanTeks,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            textCapitalization: textCapitalization,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            style: TextStyle(
              fontFamily: TemaAutentikasi.fontFamily,
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              color: gelap
                  ? TemaWarna.gelapTeksUtama
                  : TemaAutentikasi.cokelatTeks,
            ),
            decoration: InputDecoration(
              filled: false,
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              hintText: Bahasa.t(hintText),
              hintStyle: TextStyle(
                fontFamily: TemaAutentikasi.fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: gelap
                    ? TemaWarna.gelapTeksSekunder
                    : TemaAutentikasi.teksPlaceholder,
              ),
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 16, right: 10),
                child: Icon(
                  ikon,
                  size: 20,
                  color: gelap
                      ? TemaWarna.gelapAksenCokelat
                      : TemaAutentikasi.cokelatBlob,
                ),
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 44,
                minHeight: 24,
              ),
              suffixIcon: isPassword
                  ? IconButton(
                      onPressed: saatToggleSembunyi,
                      splashRadius: 20,
                      tooltip: sembunyikanTeks
                          ? Bahasa.t('Tampilkan password')
                          : Bahasa.t('Sembunyikan password'),
                      icon: Icon(
                        sembunyikanTeks
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20,
                        color: gelap
                            ? TemaWarna.gelapTeksUtama
                            : TemaAutentikasi.cokelatTeks,
                      ),
                    )
                  : null,
            ),
          ),
        ),
        if (adaGalat)
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 5),
            child: Teks(
              pesanGalat!,
              style: const TextStyle(
                fontFamily: TemaAutentikasi.fontFamily,
                fontSize: 11.5,
                color: TemaAutentikasi.merahGalat,
              ),
            ),
          ),
      ],
    );
  }
}

/// Tombol utama berbentuk kapsul penuh berwarna cokelat tua (#6E432A).
class TombolPilCokelat extends StatelessWidget {
  final String teks;
  final VoidCallback? onPressed;
  final bool sedangMemuat;

  const TombolPilCokelat({
    super.key,
    required this.teks,
    required this.onPressed,
    this.sedangMemuat = false,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: double.infinity, minHeight: 48),
      child: FilledButton(
        onPressed: sedangMemuat ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: TemaAutentikasi.cokelatBlob,
          disabledBackgroundColor: TemaAutentikasi.cokelatBlob.withAlpha(180),
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: sedangMemuat
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            : Teks(
                teks,
                style: const TextStyle(
                  fontFamily: TemaAutentikasi.fontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }
}

/// Garis pemisah horizontal dengan teks di tengah ("atau" / "atau daftar dengan").
class PemisahDenganTeks extends StatelessWidget {
  final String teks;

  const PemisahDenganTeks({super.key, required this.teks});

  @override
  Widget build(BuildContext context) {
    final gelap = TemaWarna.isGelap(context);
    final warnaGaris = gelap
        ? TemaWarna.gelapGaris
        : TemaAutentikasi.garisPemisah;
    return Row(
      children: [
        Expanded(
          child: Divider(
            height: 1,
            thickness: 1,
            color: warnaGaris,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Teks(
            teks,
            style: TextStyle(
              fontFamily: TemaAutentikasi.fontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: gelap
                  ? TemaWarna.gelapTeksSekunder
                  : TemaAutentikasi.teksPlaceholder,
            ),
          ),
        ),
        Expanded(
          child: Divider(
            height: 1,
            thickness: 1,
            color: warnaGaris,
          ),
        ),
      ],
    );
  }
}

/// Tautan teks di bagian bawah layar Login & Daftar Akun.
class TautanBawahAutentikasi extends StatelessWidget {
  final String awalan;
  final String aksi;
  final VoidCallback? onTap;

  const TautanBawahAutentikasi({
    super.key,
    required this.awalan,
    required this.aksi,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final gelap = TemaWarna.isGelap(context);
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        child: Text.rich(
          TextSpan(
            text: Bahasa.t(awalan),
            style: TextStyle(
              fontFamily: TemaAutentikasi.fontFamily,
              fontSize: 12,
              color: gelap
                  ? TemaWarna.gelapTeksSekunder
                  : TemaAutentikasi.teksPlaceholder,
            ),
            children: [
              TextSpan(
                text: Bahasa.t(aksi),
                style: TextStyle(
                  fontFamily: TemaAutentikasi.fontFamily,
                  fontWeight: FontWeight.w700,
                  color: gelap
                      ? TemaWarna.gelapAksenCokelat
                      : TemaAutentikasi.cokelatTeks,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

/// Logo vektor Google 'G' empat warna resmi.
class IkonGoogle extends StatelessWidget {
  final double ukuran;

  const IkonGoogle({super.key, this.ukuran = 22});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: ukuran,
      height: ukuran,
      child: CustomPaint(painter: _PelukisIkonGoogle()),
    );
  }
}

class _PelukisIkonGoogle extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = s * 0.20;
    final radius = (s - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Merah (atas kiri hingga kanan atas)
    canvas.drawArc(
      rect,
      -math.pi * 0.80,
      math.pi * 0.56,
      false,
      arcPaint(const Color(0xFFEA4335)),
    );
    // Kuning (kiri)
    canvas.drawArc(
      rect,
      math.pi * 0.80,
      math.pi * 0.39,
      false,
      arcPaint(const Color(0xFFFBBC05)),
    );
    // Hijau (bawah)
    canvas.drawArc(
      rect,
      math.pi * 0.19,
      math.pi * 0.63,
      false,
      arcPaint(const Color(0xFF34A853)),
    );
    // Biru (kanan bawah hingga tengah kanan)
    canvas.drawArc(
      rect,
      -0.06,
      math.pi * 0.27,
      false,
      arcPaint(const Color(0xFF4285F4)),
    );

    // Palang horizontal huruf G
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    final barTop = center.dy - stroke * 0.48;
    final barHeight = stroke * 0.96;
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(
          center.dx - s * 0.02,
          barTop,
          radius + stroke * 0.48,
          barHeight,
        ),
        bottomRight: Radius.circular(stroke * 0.25),
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
