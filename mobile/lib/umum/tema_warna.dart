import 'package:flutter/material.dart';

/// Tema warna dan konstanta desain aplikasi MakanYuk! (Kelompok 1)
class TemaWarna {
  TemaWarna._();

  // Warna Utama
  static const Color cokelatUtama = Color(0xFF6D4C41);
  static const Color cokelatTua = Color(0xFF4E342E);
  static const Color cokelatMuda = Color(0xFF8D6E63);

  // Warna Latar & Netral
  static const Color latarKrem = Color(0xFFF9F6F0);
  static const Color latarPutih = Colors.white;
  static const Color latarSangatLembut = Color(0xFFFAFAFA);
  static const Color kremTua = Color(0xFFEFE8DE);

  /// Latar banner promo/lembar info (design Figma)
  static const Color kremPeach = Color(0xFFFCE9D9);
  static const Color abuMuda = Color(0xFFF5F5F5);
  static const Color garisAbu = Color(0xFFEAEAEA);

  // Palet katalog baru (home.png & "semua menu.png")
  /// Krem lembut untuk lingkaran kategori, banner promo, dan aksen hangat.
  static const Color kremLembut = Color(0xFFFBE9D7);

  /// Cokelat karamel untuk teks aksen, harga, dan elemen aktif.
  static const Color cokelatKaramel = Color(0xFFA8551D);

  /// Cokelat tua untuk judul, tombol tambah, dan teks utama bermerek.
  static const Color cokelatPekat = Color(0xFF5D3A1A);

  // Warna Teks
  static const Color teksUtama = Color(0xFF1E1E1E);
  static const Color teksGelap = Color(0xFF2D2D2D);
  static const Color teksSekunder = Color(0xFF757575);
  static const Color teksTerang = Colors.white;

  // Warna Aksen / Status
  static const Color hitamTombol = Color(0xFF191919);
  static const Color hijauBuka = Color(0xFF2E7D32);
  static const Color merahHabis = Color(0xFFD32F2F);
  static const Color kuningBintang = Color(0xFFFFA000);

  // Palet Mode Gelap (hangat kecokelatan agar selaras dengan merek MakanYuk!)
  static const Color gelapLatar = Color(0xFF14110F);
  static const Color gelapPermukaan = Color(0xFF1D1815);
  static const Color gelapKartu = Color(0xFF251F1B);
  static const Color gelapInput = Color(0xFF2E2622);
  static const Color gelapGaris = Color(0xFF3E332C);
  static const Color gelapAksenLembut = Color(0xFF38291F);
  static const Color gelapTeksUtama = Color(0xFFF5EFEA);
  static const Color gelapTeksSekunder = Color(0xFFBBA99B);
  static const Color gelapAksenCokelat = Color(0xFFD79C6D);

  static bool isGelap(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color latarHalaman(BuildContext context) =>
      isGelap(context) ? gelapLatar : latarKrem;

  static Color latarPermukaan(BuildContext context) =>
      isGelap(context) ? gelapPermukaan : latarPutih;

  static Color latarKartu(BuildContext context) =>
      isGelap(context) ? gelapKartu : latarPutih;

  static Color latarInput(BuildContext context) =>
      isGelap(context) ? gelapInput : abuMuda;

  static Color latarAksenLembut(BuildContext context) =>
      isGelap(context) ? gelapAksenLembut : kremPeach;

  static Color latarChip(BuildContext context) =>
      isGelap(context) ? gelapInput : kremTua;

  static Color garisBatas(BuildContext context) =>
      isGelap(context) ? gelapGaris : garisAbu;

  static Color teksJudul(BuildContext context) =>
      isGelap(context) ? gelapTeksUtama : cokelatPekat;

  static Color teksIsi(BuildContext context) =>
      isGelap(context) ? gelapTeksUtama : teksUtama;

  static Color teksRedup(BuildContext context) =>
      isGelap(context) ? gelapTeksSekunder : teksSekunder;

  static Color aksenUtama(BuildContext context) =>
      isGelap(context) ? gelapAksenCokelat : cokelatUtama;

  static Color aksenHarga(BuildContext context) =>
      isGelap(context) ? gelapAksenCokelat : cokelatKaramel;

  static Color latarBadgeHijau(BuildContext context) =>
      isGelap(context) ? const Color(0xFF1B3A24) : const Color(0xFFE8F5E9);

  static Color latarBadgeMerah(BuildContext context) =>
      isGelap(context) ? const Color(0xFF3D1D1D) : const Color(0xFFFFEBEE);
}

