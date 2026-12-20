import 'package:flutter/material.dart';
import '../umum/tema_warna.dart';
import '../umum/bahasa.dart';

/// Widget bilah navigasi bawah (Bottom Navigation Bar)
/// Menampilkan 4 tab utama sesuai `home.png`:
/// Home, Riwayat Pesanan, Favorit, dan Profil.
class NavigasiBawah extends StatelessWidget {
  final int indeks;
  final ValueChanged<int> onTap;

  const NavigasiBawah({
    super.key,
    required this.indeks,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: TemaWarna.latarHalaman(context),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: TemaWarna.latarPermukaan(context),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: TemaWarna.garisBatas(context)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(10),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              _itemNavigasi(
                context,
                posisi: 0,
                ikon: Icons.home_outlined,
                ikonAktif: Icons.home_rounded,
                label: 'Home',
              ),
              _itemNavigasi(
                context,
                posisi: 1,
                ikon: Icons.receipt_long_outlined,
                ikonAktif: Icons.receipt_long_rounded,
                label: 'Riwayat Pesanan',
              ),
              _itemNavigasi(
                context,
                posisi: 2,
                ikon: Icons.favorite_border_rounded,
                ikonAktif: Icons.favorite_rounded,
                label: 'Favorit',
              ),
              _itemNavigasi(
                context,
                posisi: 3,
                ikon: Icons.person_outline_rounded,
                ikonAktif: Icons.person_rounded,
                label: 'Profil',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _itemNavigasi(
    BuildContext context, {
    required int posisi,
    required IconData ikon,
    required IconData ikonAktif,
    required String label,
  }) {
    final bool aktif = indeks == posisi;

    return Expanded(
      child: InkWell(
        onTap: () => onTap(posisi),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                aktif ? ikonAktif : ikon,
                color: aktif
                    ? TemaWarna.teksJudul(context)
                    : TemaWarna.teksRedup(context),
                size: 23,
              ),
              const SizedBox(height: 4),
              Teks(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  letterSpacing: -0.1,
                  fontWeight: aktif ? FontWeight.w700 : FontWeight.w500,
                  color: aktif
                      ? TemaWarna.teksJudul(context)
                      : TemaWarna.teksRedup(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
