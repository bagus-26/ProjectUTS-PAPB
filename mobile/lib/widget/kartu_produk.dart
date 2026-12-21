import 'package:flutter/material.dart';

import '../model/produk.dart';
import '../umum/bahasa.dart';
import '../umum/format_rupiah.dart';
import '../umum/tema_warna.dart';
import 'gambar_menu.dart';

/// Kartu menu pelanggan yang dipakai di Home (`home.png`) dan Semua Menu
/// (`semua menu.png`).
///
/// Produk yang stoknya habis tetap ditampilkan dengan gaya super-app (Gojek/Grab):
/// gambar desaturated/redup, badge `Habis`, dan tombol `+` dinonaktifkan agar
/// pelanggan mengetahui menu tersebut memang ada tetapi sedang kosong.
class KartuProduk extends StatelessWidget {
  final Produk produk;
  final VoidCallback onTap;
  final VoidCallback? onTambah;
  final VoidCallback? onFavorit;
  final bool isFavorit;

  /// Badge kategori di pojok kiri atas gambar (tampilan Semua Menu).
  final bool tampilkanBadgeKategori;

  /// Tombol hati di pojok kanan atas gambar (tampilan Semua Menu).
  final bool tampilkanFavorit;

  /// Baris rating bintang (tampilan Semua Menu).
  final bool tampilkanRating;

  const KartuProduk({
    super.key,
    required this.produk,
    required this.onTap,
    this.onTambah,
    this.onFavorit,
    this.isFavorit = false,
    this.tampilkanBadgeKategori = false,
    this.tampilkanFavorit = false,
    this.tampilkanRating = false,
  });

  static const ColorFilter _filterAbu = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0,      0,      0,      1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final bool habis = !produk.dapatDipesan;
    final Widget gambarMenu = GambarMenu(
      produkId: produk.id,
      nama: produk.nama,
      kategori: produk.kategori,
      gambarUrl: produk.gambarUrl,
    );

    return Container(
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: TemaWarna.isGelap(context)
              ? TemaWarna.gelapGaris
              : const Color(0xFFF4EFE9),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(TemaWarna.isGelap(context) ? 40 : 10),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Gambar menu dengan badge kategori, favorit, & overlay stok habis
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: habis
                              ? ColorFiltered(
                                  colorFilter: _filterAbu,
                                  child: gambarMenu,
                                )
                              : gambarMenu,
                        ),
                      ),
                      if (habis)
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: ColoredBox(
                              color: Colors.black.withAlpha(90),
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withAlpha(190),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: Colors.white.withAlpha(80),
                                    ),
                                  ),
                                  child: const Teks(
                                    'Habis',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (tampilkanBadgeKategori)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: TemaWarna.latarKartu(
                                context,
                              ).withAlpha(242),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Teks(
                              produk.kategori,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: TemaWarna.teksIsi(context),
                              ),
                            ),
                          ),
                        ),
                      if (tampilkanFavorit && onFavorit != null)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Material(
                            color: Colors.transparent,
                            shape: const CircleBorder(),
                            child: InkWell(
                              onTap: onFavorit,
                              customBorder: const CircleBorder(),
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: TemaWarna.latarKartu(
                                    context,
                                  ).withAlpha(242),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withAlpha(12),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  isFavorit
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  size: 18,
                                  color: isFavorit
                                      ? Colors.red
                                      : TemaWarna.teksRedup(context),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // 2. Rating bintang (khusus Semua Menu)
                if (tampilkanRating) ...[
                  const SizedBox(height: 8),
                  Opacity(
                    opacity: habis ? 0.58 : 1,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: TemaWarna.kuningBintang,
                        ),
                        const SizedBox(width: 4),
                        Teks(
                          _rating,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: TemaWarna.teksIsi(context),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Teks(
                            '($_jumlahUlasan)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: TemaWarna.teksRedup(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 8),

                // 3. Nama menu
                Opacity(
                  opacity: habis ? 0.58 : 1,
                  child: Teks(
                    produk.nama,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: TemaWarna.teksIsi(context),
                    ),
                  ),
                ),

                const SizedBox(height: 6),

                // 4. Harga & tombol tambah ke keranjang
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Opacity(
                        opacity: habis ? 0.58 : 1,
                        child: Teks(
                          formatRupiah(produk.harga),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: habis
                                ? TemaWarna.teksRedup(context)
                                : TemaWarna.aksenHarga(context),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (habis)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: TemaWarna.latarInput(context),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: TemaWarna.garisBatas(context),
                          ),
                        ),
                        child: Teks(
                          'Habis',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: TemaWarna.teksRedup(context),
                          ),
                        ),
                      )
                    else
                      Semantics(
                        button: true,
                        label: Bahasa.t('Tambah ${produk.nama} ke keranjang'),
                        child: Material(
                          color: TemaWarna.cokelatPekat,
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: onTambah,
                            customBorder: const CircleBorder(),
                            child: const SizedBox(
                              width: 34,
                              height: 34,
                              child: Icon(
                                Icons.add_rounded,
                                size: 21,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Rating tampilan fallback bila server belum mengirim rating rata-rata.
  String get _rating {
    if (produk.jumlahUlasan > 0 && produk.ratingRataRata > 0) {
      return produk.ratingRataRata.toStringAsFixed(1);
    }
    final nilai = 4.5 + (produk.id % 5) * 0.1;
    return nilai.toStringAsFixed(1);
  }

  /// Jumlah ulasan tampilan fallback.
  int get _jumlahUlasan => produk.jumlahUlasan > 0
      ? produk.jumlahUlasan
      : 60 + (produk.id * 37) % 160;
}
