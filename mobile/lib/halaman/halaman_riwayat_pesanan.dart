import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../model/pesanan.dart';
import '../pengelola/pengelola_keranjang.dart';
import '../umum/keadaan_muat.dart';
import '../umum/tema_warna.dart';
import '../umum/format_rupiah.dart';
import '../umum/galat_ui.dart';
import '../widget/tampilan_galat.dart';
import '../widget/tampilan_kosong.dart';
import '../widget/tampilan_muat.dart';
import '../widget/gambar_menu.dart';
import '../widget/sheet_ulasan_produk.dart';
import 'halaman_checkout.dart';
import 'halaman_detail_pesanan.dart';
import 'halaman_utama.dart';
import '../umum/bahasa.dart';

/// Halaman Riwayat Pesanan (MakanYuk! - Kelompok 1)
///
/// Sesuai PRD 7.1 & A4-05: `GET /api/pesanan` (terbaru dahulu, diatur server),
/// daftar + status, keadaan kosong, dan navigasi ke Rincian Pesanan.
/// Tidak ada fixture lokal — seluruh data berasal dari server.
class HalamanRiwayatPesanan extends StatefulWidget {
  final VoidCallback? saatPilihMenu;

  /// Aksi tombol back di AppBar. Bila null, memakai [saatPilihMenu].
  final VoidCallback? saatKembali;

  const HalamanRiwayatPesanan({
    super.key,
    this.saatPilihMenu,
    this.saatKembali,
  });

  @override
  State<HalamanRiwayatPesanan> createState() => _HalamanRiwayatPesananState();
}

class _HalamanRiwayatPesananState extends State<HalamanRiwayatPesanan>
    with WidgetsBindingObserver {
  final LayananApi _layanan = LayananApi();

  // Empat keadaan layar eksplisit (PRD 7.2)
  KeadaanMuat _keadaan = KeadaanMuat.memuat;
  List<Pesanan> _daftarPesanan = [];
  GalatApi? _galat;

  String _filterTerpilih = 'Semua';
  bool _bannerTampil = true;
  bool _sedangPesanLagi = false;
  int _halamanSekarang = 1;
  bool _adaBerikutnya = false;
  bool _memuatLagi = false;
  bool _sedangMemuatSenyap = false;
  Timer? _timerPembaruan;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _muatRiwayat();
    _mulaiPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _mulaiPolling(muatSekarang: true);
    } else {
      _hentikanPolling();
    }
  }

  void _mulaiPolling({bool muatSekarang = false}) {
    _hentikanPolling();
    if (muatSekarang) {
      unawaited(_muatRiwayatSenyap());
    }
    _timerPembaruan = Timer.periodic(
      const Duration(seconds: 3),
      (_) => unawaited(_muatRiwayatSenyap()),
    );
  }

  void _hentikanPolling() {
    _timerPembaruan?.cancel();
    _timerPembaruan = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hentikanPolling();
    super.dispose();
  }

  /// Pembaruan senyap tiap 3 detik.
  Future<void> _muatRiwayatSenyap() async {
    if (_sedangPesanLagi || _memuatLagi || _sedangMemuatSenyap) return;
    _sedangMemuatSenyap = true;

    try {
      final hasil = await _layanan.ambilDaftarPesananBerhalaman(
        halaman: 1,
        perHalaman: _halamanSekarang * 15,
      );
      if (!mounted) return;
      setState(() {
        _daftarPesanan = hasil.items;
        _adaBerikutnya = hasil.adaBerikutnya;
        _keadaan = hasil.items.isEmpty
            ? KeadaanMuat.kosong
            : KeadaanMuat.berhasil;
      });
    } catch (_) {
      // Abaikan galat polling.
    } finally {
      _sedangMemuatSenyap = false;
    }
  }

  Future<void> _muatRiwayat() async {
    setState(() {
      _keadaan = KeadaanMuat.memuat;
      _galat = null;
      _halamanSekarang = 1;
      _adaBerikutnya = false;
    });

    try {
      final hasil = await _layanan.ambilDaftarPesananBerhalaman(
        halaman: 1,
        perHalaman: 15,
      );
      if (!mounted) return;

      setState(() {
        _daftarPesanan = hasil.items;
        _adaBerikutnya = hasil.adaBerikutnya;
        _keadaan = hasil.items.isEmpty
            ? KeadaanMuat.kosong
            : KeadaanMuat.berhasil;
      });
    } on GalatApi catch (g) {
      if (!mounted) return;
      setState(() {
        _galat = g;
        _keadaan = KeadaanMuat.galat;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _galat = GalatApi.umum();
        _keadaan = KeadaanMuat.galat;
      });
    }
  }

  Future<void> _muatBerikutnya() async {
    if (_memuatLagi || !_adaBerikutnya) return;
    setState(() => _memuatLagi = true);
    final targetHalaman = _halamanSekarang + 1;
    try {
      final hasil = await _layanan.ambilDaftarPesananBerhalaman(
        halaman: targetHalaman,
        perHalaman: 15,
      );
      if (!mounted) return;
      setState(() {
        _halamanSekarang = targetHalaman;
        _daftarPesanan = [..._daftarPesanan, ...hasil.items];
        _adaBerikutnya = hasil.adaBerikutnya;
      });
    } catch (_) {
      // Abaikan galat pemuatan halaman tambahan; pengguna bisa mencoba lagi.
    } finally {
      if (mounted) setState(() => _memuatLagi = false);
    }
  }

  Future<void> _bukaUlasanPesanan(Pesanan pesanan) async {
    Pesanan target = pesanan;
    if (target.items.isEmpty) {
      try {
        target = await _layanan.ambilRincianPesanan(pesanan.id);
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Teks('Gagal memuat rincian menu untuk diulas.'),
          ),
        );
        return;
      }
    }

    if (!mounted) return;
    if (!target.items.any((i) => i.produkId != null)) {
      _bukaDetailPesanan(target);
      return;
    }

    final berhasil = await tampilkanSheetUlasanPesanan(
      context: context,
      pesananId: target.id,
      items: target.items,
    );

    if (berhasil == true && mounted) {
      await _muatRiwayatSenyap();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Teks('Terima kasih! Ulasan, foto/video berhasil disimpan.'),
          ),
        );
    }
  }

  void _bukaDetailPesanan(Pesanan pesanan) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => HalamanDetailPesanan(pesananId: pesanan.id),
      ),
    );
  }

  /// Kembali ke Katalog (dipakai saat halaman ini berdiri sendiri).
  void _keKatalog() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const HalamanUtama()),
      (route) => false,
    );
  }

  /// "Pesan Lagi" — memasukkan item pesanan lama lalu langsung membuka
  /// Halaman Checkout agar pelanggan dapat langsung melanjutkan pembayaran.
  Future<void> _pesanLagi(Pesanan pesanan) async {
    if (_sedangPesanLagi) return;

    setState(() => _sedangPesanLagi = true);
    final keranjang = context.read<PengelolaKeranjang>();

    try {
      Pesanan target = pesanan;
      if (target.items.isEmpty) {
        target = await _layanan.ambilRincianPesanan(pesanan.id);
      }

      if (target.items.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Teks('Item pesanan tidak ditemukan untuk dipesan lagi.'),
            ),
          );
        return;
      }

      if (keranjang.isi == null) {
        try {
          await keranjang.segarkan();
        } catch (_) {}
      }
      final itemLama = keranjang.items.toList(growable: false);

      for (final lama in itemLama) {
        try {
          await _layanan.hapusItemKeranjang(lama.id);
        } catch (_) {}
      }

      int berhasil = 0;
      int dilewati = 0;
      String? galatTerakhir;

      for (final item in target.items) {
        if (item.produkId == null) {
          dilewati++;
          continue;
        }

        int? varianId;
        if (item.varianNama != null && item.varianNama!.trim().isNotEmpty) {
          try {
            final produk = await _layanan.ambilRincianProduk(item.produkId!);
            varianId = produk.idVarian(item.varianNama!);
          } catch (_) {}
        }

        try {
          await _layanan.tambahKeKeranjang(
            produkId: item.produkId!,
            jumlah: item.jumlah,
            varianId: varianId,
            tingkatPedas: item.tingkatPedas,
            catatan: item.catatan,
          );
          berhasil++;
        } on GalatApi catch (g) {
          dilewati++;
          galatTerakhir = pesanGalat(g);
        } catch (_) {
          dilewati++;
        }
      }

      if (berhasil == 0 && itemLama.isNotEmpty) {
        for (final lama in itemLama) {
          try {
            await _layanan.tambahKeKeranjang(
              produkId: lama.produkId,
              jumlah: lama.jumlah,
              varianId: lama.varian?.id,
              tingkatPedas: lama.tingkatPedas,
              catatan: lama.catatan,
            );
          } catch (_) {}
        }
      }

      await keranjang.segarkan();

      if (!mounted) return;
      if (berhasil == 0) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              backgroundColor: TemaWarna.merahHabis,
              content: Teks(
                galatTerakhir ?? 'Menu tidak dapat ditambahkan untuk checkout.',
              ),
            ),
          );
        return;
      }

      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      if (dilewati > 0) {
        messenger.showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(milliseconds: 2200),
            backgroundColor: TemaWarna.hitamTombol,
            content: Teks(
              '$berhasil menu siap checkout, $dilewati dilewati.',
            ),
          ),
        );
      }

      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (context) => const HalamanCheckout()));
    } finally {
      if (mounted) setState(() => _sedangPesanLagi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaWarna.latarHalaman(context),
      appBar: AppBar(
        backgroundColor: TemaWarna.latarHalaman(context),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: TemaWarna.teksIsi(context),
          ),
          onPressed: () {
            if (widget.saatKembali != null) {
              widget.saatKembali!();
            } else if (widget.saatPilihMenu != null) {
              widget.saatPilihMenu!();
            } else {
              _keKatalog();
            }
          },
        ),
        title: Teks(
          'Riwayat Pesanan',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: TemaWarna.teksIsi(context),
          ),
        ),
      ),
      body: _bangunKonten(),
    );
  }

  Widget _bangunKonten() {
    switch (_keadaan) {
      case KeadaanMuat.memuat:
        return const TampilanMuat(pesan: 'Memuat riwayat pesanan...');

      case KeadaanMuat.galat:
        return TampilanGalat(
          galat: _galat,
          saatCobaLagi: _muatRiwayat,
        );

      case KeadaanMuat.kosong:
        return TampilanKosong(
          ikon: Icons.receipt_long_outlined,
          judul: 'Belum Ada Pesanan',
          pesan: 'Kamu belum pernah membuat pesanan makanan atau minuman.',
          teksAksi: 'Pesan Menu Sekarang',
          saatAksiDitekan: widget.saatPilihMenu ?? _keKatalog,
        );

      case KeadaanMuat.berhasil:
        return _bangunDaftar();
    }
  }

  Widget _bangunDaftar() {
    final List<String> statusFilter = switch (_filterTerpilih) {
      'Selesai' => const ['selesai'],
      'Dibatalkan' => const ['dibatalkan'],
      _ => const [],
    };
    final pesananTampil = statusFilter.isEmpty
        ? _daftarPesanan
        : _daftarPesanan
            .where((p) => statusFilter.contains(p.status))
            .toList();

    return RefreshIndicator(
      color: TemaWarna.cokelatUtama,
      onRefresh: _muatRiwayat,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          // Banner keberhasilan (design Figma, bisa ditutup)
          if (_bannerTampil) _bannerSelesai(),

          // Filter status: Semua, Selesai, Dibatalkan
          Row(
            children: ['Semua', 'Selesai', 'Dibatalkan'].map((f) {
              final aktif = _filterTerpilih == f;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Teks(f),
                  selected: aktif,
                  onSelected: (val) {
                    if (val) setState(() => _filterTerpilih = f);
                  },
                  selectedColor: TemaWarna.cokelatUtama,
                  backgroundColor: TemaWarna.latarKartu(context),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: aktif ? Colors.white : TemaWarna.teksIsi(context),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: aktif
                          ? TemaWarna.cokelatUtama
                          : TemaWarna.garisBatas(context),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 16),

          if (pesananTampil.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Teks(
                  'Tidak ada pesanan berstatus ${Bahasa.t(_filterTerpilih)}.',
                  style: TextStyle(color: TemaWarna.teksRedup(context)),
                ),
              ),
            )
          else ...[
            ...pesananTampil.map(_kartuPesanan),
            if (_adaBerikutnya)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _memuatLagi ? null : _muatBerikutnya,
                    child: Teks(
                      _memuatLagi ? 'Memuat...' : 'Muat lebih banyak',
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _bannerSelesai() {
    return Container(
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: TemaWarna.latarAksenLembut(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: TemaWarna.latarBadgeHijau(context),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_outline_rounded,
              color: TemaWarna.hijauBuka,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Teks(
                  'Pesanan Berhasil Diselesaikan!',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: TemaWarna.teksIsi(context),
                  ),
                ),
                const SizedBox(height: 2),
                Teks(
                  'Terima kasih telah menikmati sajian MakanYuk!.',
                  style: TextStyle(
                    fontSize: 11,
                    color: TemaWarna.teksRedup(context),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: Bahasa.t('Tutup'),
            icon: const Icon(Icons.close_rounded, size: 18),
            color: TemaWarna.teksRedup(context),
            onPressed: () => setState(() => _bannerTampil = false),
          ),
        ],
      ),
    );
  }

  Widget _kartuPesanan(Pesanan pesanan) {
    final bool selesai = pesanan.status == 'selesai';
    final bool batal = pesanan.status == 'dibatalkan';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Teks(
                  '${_formatWaktu(pesanan.dibuatPada)}\n${pesanan.nomorPesanan}',
                  style: TextStyle(
                    fontSize: 12,
                    color: TemaWarna.teksRedup(context),
                    height: 1.4,
                  ),
                ),
              ),
              _lencanaStatus(pesanan, selesai: selesai, batal: batal),
            ],
          ),
          const Divider(height: 20),
          InkWell(
            onTap: () => _bukaDetailPesanan(pesanan),
            borderRadius: BorderRadius.circular(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: GambarMenu(
                      produkId: pesanan.items.isEmpty
                          ? null
                          : pesanan.items.first.produkId,
                      nama: pesanan.items.isEmpty
                          ? ''
                          : pesanan.items.first.namaProduk,
                      kategori: pesanan.items.isEmpty
                          ? 'Makanan'
                          : pesanan.items.first.kategori,
                      gambarUrl: pesanan.items.isEmpty
                          ? null
                          : pesanan.items.first.gambarUrl,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Teks(
                        _ringkasanMenu(pesanan),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: TemaWarna.teksIsi(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Teks(
                        _subItem(pesanan),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: TemaWarna.teksRedup(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Teks(
                        '${formatRupiah(pesanan.total)} • ${pesanan.items.length} Menu',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: TemaWarna.aksenHarga(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: TemaWarna.teksRedup(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (selesai) ...[
                Builder(
                  builder: (_) {
                    final daftarRating = pesanan.items
                        .map((i) => i.ulasanSaya?.rating)
                        .whereType<int>()
                        .toList();
                    final sudahDiulas = daftarRating.isNotEmpty;
                    final rata = sudahDiulas
                        ? daftarRating.reduce((a, b) => a + b) /
                              daftarRating.length
                        : 0.0;
                    return OutlinedButton.icon(
                      onPressed: () => _bukaUlasanPesanan(pesanan),
                      icon: Icon(
                        sudahDiulas
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 16,
                        color: sudahDiulas ? Colors.amber.shade700 : null,
                      ),
                      label: Teks(
                        sudahDiulas
                            ? 'Sudah Diulas (${rata.toStringAsFixed(1)})'
                            : 'Beri Ulasan',
                        style: const TextStyle(fontSize: 12),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: sudahDiulas
                            ? TemaWarna.aksenHarga(context)
                            : TemaWarna.teksIsi(context),
                        side: BorderSide(
                          color: sudahDiulas
                              ? TemaWarna.aksenHarga(context)
                              : TemaWarna.garisBatas(context),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),
              ],
              FilledButton.icon(
                onPressed:
                    _sedangPesanLagi ? null : () => _pesanLagi(pesanan),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Teks(
                  'Pesan Lagi',
                  style: TextStyle(fontSize: 12),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: TemaWarna.cokelatUtama,
                  disabledBackgroundColor: Colors.grey.shade300,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _lencanaStatus(
    Pesanan pesanan, {
    required bool selesai,
    required bool batal,
  }) {
    final (warnaLatar, warnaTeks) = selesai
        ? (TemaWarna.latarBadgeHijau(context), TemaWarna.hijauBuka)
        : batal
            ? (TemaWarna.latarBadgeMerah(context), TemaWarna.merahHabis)
            : (TemaWarna.latarAksenLembut(context), TemaWarna.aksenHarga(context));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: warnaLatar,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Teks(
        '● ${pesanan.labelStatus}',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: warnaTeks,
        ),
      ),
    );
  }

  /// Nama menu utama, mis. `Iced Latte + 1 Menu lainnya`.
  String _ringkasanMenu(Pesanan pesanan) {
    if (pesanan.items.isEmpty) return 'Pesanan ${pesanan.nomorPesanan}';

    final pertama = pesanan.items.first.namaProduk;
    final sisa = pesanan.items.length - 1;

    return sisa > 0 ? '$pertama + $sisa Menu lainnya' : pertama;
  }

  String _subItem(Pesanan pesanan) {
    if (pesanan.items.length > 1) return pesanan.items[1].namaProduk;

    final catatan = pesanan.items.isEmpty
        ? null
        : pesanan.items.first.catatan?.trim();
    if (catatan != null && catatan.isNotEmpty) return catatan;

    return pesanan.namaMetode ?? pesanan.labelStatus;
  }

  /// Menampilkan `created_at` server tanpa bagian milidetik/zona.
  String _formatWaktu(String? raw) {
    if (raw == null || raw.isEmpty) return '-';

    return raw.replaceFirst('T', ' ').split('.').first;
  }
}
