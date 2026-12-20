import 'package:flutter/material.dart';
import '../umum/format_rupiah.dart';
import '../umum/tema_warna.dart';
import '../widget/tombol_utama.dart';
import '../umum/bahasa.dart';

/// Halaman Konfirmasi Pesanan Selesai
class HalamanKonfirmasiPesanan extends StatelessWidget {
  final String nomorPesanan;
  final int totalBayar;

  const HalamanKonfirmasiPesanan({
    super.key,
    required this.nomorPesanan,
    required this.totalBayar,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaWarna.latarHalaman(context),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: TemaWarna.isGelap(context)
                      ? TemaWarna.cokelatUtama
                      : TemaWarna.hitamTombol,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 48),
              ),
              const SizedBox(height: 24),
              Teks(
                'Pesanan Diterima!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: TemaWarna.teksIsi(context),
                ),
              ),
              const SizedBox(height: 8),
              Teks(
                'Nomor Pesanan: $nomorPesanan\nTotal: ${formatRupiah(totalBayar)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: TemaWarna.teksRedup(context),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),
              TombolUtama(
                teks: 'Kembali ke Katalog',
                onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

