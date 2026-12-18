import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../model/notifikasi.dart';
import '../pengelola/pengelola_notifikasi.dart';
import '../umum/bahasa.dart';
import '../umum/tema_warna.dart';
import '../widget/tampilan_galat.dart';
import '../widget/tampilan_muat.dart';
import 'halaman_bantuan.dart';
import 'halaman_detail_pesanan.dart';
import 'halaman_promo.dart';

/// Daftar notifikasi lonceng pelanggan (`GET /api/notifications`).
///
/// Setiap kartu notifikasi dapat diklik untuk membuka rincian lengkap beserta
/// tautan langsung ke detail pesanan, pusat bantuan CS, atau halaman promo.
class HalamanNotifikasi extends StatefulWidget {
  const HalamanNotifikasi({super.key});

  @override
  State<HalamanNotifikasi> createState() => _HalamanNotifikasiState();
}

class _HalamanNotifikasiState extends State<HalamanNotifikasi> {
  final LayananApi _api = LayananApi();

  DaftarNotifikasi _daftar = const DaftarNotifikasi();
  String? _galat;
  bool _memuat = true;

  @override
  void initState() {
    super.initState();
    _muatNotifikasi();
  }

  Future<void> _muatNotifikasi({bool tampilkanMemuat = true}) async {
    if (tampilkanMemuat) {
      setState(() {
        _memuat = true;
        _galat = null;
      });
    }

    try {
      final daftar = await _api.ambilNotifikasi();
      if (!mounted) return;
      setState(() {
        _daftar = daftar;
        _memuat = false;
        _galat = null;
      });

      if (daftar.jumlahBelumDibaca > 0) {
        try {
          await _api.tandaiNotifikasiTerbaca();
          if (!mounted) return;
          context.read<PengelolaNotifikasi>().tandaiTerbaca();
        } catch (_) {
          // Lencana akan dicoba lagi pada kunjungan berikutnya.
        }
      }
    } on GalatApi catch (galat) {
      if (!mounted) return;
      setState(() {
        _galat = galat.pesan;
        _memuat = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _galat = 'Notifikasi tidak dapat dimuat. Coba lagi.';
        _memuat = false;
      });
    }
  }

  Future<void> _bukaDetailNotifikasi(Notifikasi notifikasi) async {
    if (!notifikasi.sudahDibaca) {
      try {
        await _api.tandaiSatuNotifikasiTerbaca(notifikasi.id);
      } catch (_) {}
    }

    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final labelAksi = notifikasi.pesananId != null
            ? 'Lihat Detail Pesanan'
            : switch (notifikasi.tipe) {
                'support' => 'Buka Chat CS',
                'poin' => 'Lihat Poin & Promo',
                _ => null,
              };

        return Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          decoration: BoxDecoration(
            color: TemaWarna.latarKartu(ctx),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: TemaWarna.garisBatas(ctx),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: TemaWarna.latarAksenLembut(ctx),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Teks(
                        switch (notifikasi.tipe) {
                          'pesanan' => 'Info Pesanan',
                          'poin' => 'Poin Reward',
                          'support' => 'Balasan CS',
                          _ => 'Notifikasi',
                        },
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: TemaWarna.aksenUtama(ctx),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Teks(
                      _formatWaktu(notifikasi.dibuatPada),
                      style: TextStyle(
                        fontSize: 11,
                        color: TemaWarna.teksRedup(ctx),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Teks(
                  notifikasi.judul,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: TemaWarna.teksIsi(ctx),
                  ),
                ),
                const SizedBox(height: 8),
                Teks(
                  notifikasi.pesan,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: TemaWarna.teksRedup(ctx),
                  ),
                ),
                const SizedBox(height: 18),
                if (labelAksi != null) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: TemaWarna.cokelatUtama,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        if (!mounted) return;
                        if (notifikasi.pesananId != null) {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => HalamanDetailPesanan(
                                pesananId: notifikasi.pesananId!,
                              ),
                            ),
                          );
                        } else if (notifikasi.tipe == 'support') {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const HalamanBantuan(),
                            ),
                          );
                        } else if (notifikasi.tipe == 'poin') {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const HalamanPromo(),
                            ),
                          );
                        }
                      },
                      child: Teks(
                        labelAksi,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Teks('Tutup'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaWarna.latarHalaman(context),
      appBar: AppBar(
        backgroundColor: TemaWarna.latarHalaman(context),
        surfaceTintColor: Colors.transparent,
        title: const Teks(
          'Notifikasi',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: Bahasa.t('Muat ulang'),
            onPressed: () => _muatNotifikasi(tampilkanMemuat: false),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _bangunIsi(),
    );
  }

  Widget _bangunIsi() {
    if (_memuat) {
      return const TampilanMuat(pesan: 'Memuat notifikasi...');
    }

    if (_galat != null) {
      return TampilanGalat(
        pesanKustom: _galat,
        saatCobaLagi: _muatNotifikasi,
      );
    }

    if (_daftar.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 86,
                height: 86,
                decoration: BoxDecoration(
                  color: TemaWarna.latarAksenLembut(context),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.notifications_none_rounded,
                  size: 44,
                  color: TemaWarna.aksenHarga(context),
                ),
              ),
              const SizedBox(height: 16),
              Teks(
                'Belum ada notifikasi',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: TemaWarna.teksIsi(context),
                ),
              ),
              const SizedBox(height: 6),
              Teks(
                'Info pesanan, poin reward, dan balasan CS akan muncul di sini.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: TemaWarna.teksRedup(context),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: TemaWarna.cokelatKaramel,
      onRefresh: () => _muatNotifikasi(tampilkanMemuat: false),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        itemCount: _daftar.items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) => _kartu(_daftar.items[index]),
      ),
    );
  }

  Widget _kartu(Notifikasi notifikasi) {
    final (IconData ikon, Color warna) = switch (notifikasi.tipe) {
      'poin' => (Icons.stars_rounded, TemaWarna.kuningBintang),
      'support' => (Icons.support_agent_rounded, TemaWarna.cokelatKaramel),
      'pesanan' => (Icons.receipt_long_rounded, TemaWarna.cokelatUtama),
      _ => (Icons.notifications_rounded, TemaWarna.cokelatKaramel),
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _bukaDetailNotifikasi(notifikasi),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: notifikasi.sudahDibaca
                ? TemaWarna.latarKartu(context)
                : TemaWarna.latarAksenLembut(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: notifikasi.sudahDibaca
                  ? TemaWarna.garisBatas(context)
                  : TemaWarna.aksenHarga(context).withAlpha(70),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: TemaWarna.latarInput(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(ikon, color: warna, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Teks(
                            notifikasi.judul,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: TemaWarna.teksIsi(context),
                              fontWeight: notifikasi.sudahDibaca
                                  ? FontWeight.w600
                                  : FontWeight.w800,
                            ),
                          ),
                        ),
                        if (!notifikasi.sudahDibaca)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: TemaWarna.cokelatKaramel,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Teks(
                      notifikasi.pesan,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: TemaWarna.teksRedup(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Teks(
                            _formatWaktu(notifikasi.dibuatPada),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: TemaWarna.teksRedup(context),
                            ),
                          ),
                        ),
                        Teks(
                          'Buka detail ›',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: TemaWarna.aksenHarga(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatWaktu(String? teks) {
  if (teks == null || teks.isEmpty) return '';
  final waktu = DateTime.tryParse(teks);
  if (waktu == null) return '';

  const bulan = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  final lokal = waktu.toLocal();
  final jam = lokal.hour.toString().padLeft(2, '0');
  final menit = lokal.minute.toString().padLeft(2, '0');

  return '${lokal.day} ${Bahasa.t(bulan[lokal.month - 1])} ${lokal.year} • $jam:$menit';
}
