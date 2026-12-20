import 'package:flutter/material.dart';
import '../umum/format_rupiah.dart';
import '../umum/tema_warna.dart';
import '../umum/bahasa.dart';

/// Widget kartu pesanan untuk riwayat pesanan
class KartuPesanan extends StatelessWidget {
  final String nomorPesanan;
  final String tanggal;
  final String status;
  final String namaProdukUtama;
  final int jumlahItem;
  final int totalHarga;
  final VoidCallback? onTap;

  const KartuPesanan({
    super.key,
    required this.nomorPesanan,
    required this.tanggal,
    required this.status,
    required this.namaProdukUtama,
    required this.jumlahItem,
    required this.totalHarga,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isSelesai = status.toLowerCase() == 'selesai';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: TemaWarna.garisBatas(context)),
      ),
      color: TemaWarna.latarKartu(context),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Teks(
                    nomorPesanan,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: TemaWarna.teksIsi(context),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isSelesai
                          ? TemaWarna.latarBadgeHijau(context)
                          : TemaWarna.latarAksenLembut(context),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Teks(
                      status,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isSelesai
                            ? TemaWarna.hijauBuka
                            : TemaWarna.aksenHarga(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Teks(
                tanggal,
                style: TextStyle(fontSize: 11, color: TemaWarna.teksRedup(context)),
              ),
              const Divider(height: 16),
              Teks(
                namaProdukUtama,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: TemaWarna.teksIsi(context),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Teks(
                    '$jumlahItem Menu',
                    style: TextStyle(fontSize: 12, color: TemaWarna.teksRedup(context)),
                  ),
                  Teks(
                    formatRupiah(totalHarga),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: TemaWarna.cokelatUtama,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

