import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../model/pesanan.dart';
import '../umum/keadaan_muat.dart';
import '../umum/tema_warna.dart';
import '../umum/format_rupiah.dart';
import '../umum/galat_ui.dart';
import '../umum/notifikasi_atas.dart';
import '../widget/tampilan_galat.dart';
import '../widget/tampilan_kosong.dart';
import '../widget/tampilan_muat.dart';
import '../widget/tombol_utama.dart';
import '../widget/gambar_menu.dart';
import '../widget/peta_lokasi.dart';
import '../widget/sheet_ulasan_produk.dart';
import 'halaman_pembayaran_xendit.dart';
import 'halaman_riwayat_pesanan.dart';
import 'halaman_utama.dart';
import '../umum/bahasa.dart';

/// Halaman Rincian Pesanan (`HalamanRincianPesanan` pada PRD 7.1).
///
/// * `GET /pesanan/{id}` — nomor, status, item + harga saat beli, total, metode.
/// * `PATCH /pesanan/{id}/status` — tombol terima mengirim `selesai`
///   (PRD Bagian 6.7); tombol **Batalkan Pesanan** mengirim `dibatalkan`
///   (stok dikembalikan dan invoice Xendit yang belum dibayar dimatikan oleh
///   server).
/// * Setelah aksi final → Katalog dengan tumpukan dibersihkan
///   (`pushAndRemoveUntil`).
class HalamanDetailPesanan extends StatefulWidget {
  final int pesananId;

  const HalamanDetailPesanan({super.key, required this.pesananId});

  @override
  State<HalamanDetailPesanan> createState() => _HalamanDetailPesananState();
}

class _HalamanDetailPesananState extends State<HalamanDetailPesanan>
    with WidgetsBindingObserver {
  final LayananApi _layanan = LayananApi();

  // Empat keadaan layar eksplisit (PRD 7.2)
  KeadaanMuat _keadaan = KeadaanMuat.memuat;
  Pesanan? _pesanan;
  GalatApi? _galat;

  bool _sedangMengirim = false;
  bool _sedangMenyiapkanPembayaran = false;
  bool _sedangMemuatSenyap = false;
  Map<String, dynamic>? _tracking;
  Timer? _timerPembaruan;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _muatRincian();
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
      unawaited(_muatRincianSenyap());
    }
    _timerPembaruan = Timer.periodic(
      const Duration(seconds: 3),
      (_) => unawaited(_muatRincianSenyap()),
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

  /// Pembaruan senyap tiap 3 detik: tidak mengubah keadaan memuat.
  Future<void> _muatRincianSenyap() async {
    if (_sedangMengirim || _sedangMemuatSenyap) return;
    _sedangMemuatSenyap = true;

    try {
      final hasil = await _layanan.ambilRincianPesanan(widget.pesananId);
      Map<String, dynamic>? tracking;
      if (hasil.status == 'dikirim') {
        try {
          tracking = await _layanan.ambilTrackingPesanan(widget.pesananId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _pesanan = hasil;
        if (tracking != null) _tracking = tracking;
      });
    } catch (_) {
      // Abaikan galat polling agar tidak mengganggu UI.
    } finally {
      _sedangMemuatSenyap = false;
    }
  }

  Future<void> _muatRincian() async {
    setState(() {
      _keadaan = KeadaanMuat.memuat;
      _galat = null;
    });

    try {
      final hasil = await _layanan.ambilRincianPesanan(widget.pesananId);
      Map<String, dynamic>? tracking;
      if (hasil.status == 'dikirim') {
        try {
          tracking = await _layanan.ambilTrackingPesanan(widget.pesananId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _pesanan = hasil;
        _tracking = tracking;
        _keadaan = KeadaanMuat.berhasil;
      });
    } on GalatApi catch (g) {
      if (!mounted) return;
      setState(() {
        _galat = g;
        _keadaan = g.jenis == JenisGalat.tidakDitemukan
            ? KeadaanMuat.kosong
            : KeadaanMuat.galat;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _galat = GalatApi.umum();
        _keadaan = KeadaanMuat.galat;
      });
    }
  }

  /// `PATCH /api/pesanan/{id}/status` — hanya transisi sah (PRD 6.7).
  /// 409/422 tampil inline tanpa pindah halaman (PRD 7.3).
  Future<void> _ubahStatus(
    String statusTujuan, {
    String? alasanPembatalan,
  }) async {
    if (_sedangMengirim) return;

    setState(() => _sedangMengirim = true);
    try {
      final hasil = await _layanan.ubahStatusPesanan(
        id: widget.pesananId,
        status: statusTujuan,
        alasanPembatalan: alasanPembatalan,
      );
      if (!mounted) return;
      setState(() => _pesanan = hasil);

      if (statusTujuan == 'selesai') _tampilkanKonfirmasiDiterima();
    } on GalatApi catch (g) {
      if (!mounted) return;
      tampilkanGalat(context, g);
      // Segarkan agar layar konsisten dengan keadaan server
      await _muatRincian();
    } catch (_) {
      if (!mounted) return;
      tampilkanGalat(context, GalatApi.umum());
    } finally {
      if (mounted) setState(() => _sedangMengirim = false);
    }
  }

  /// Membatalkan pesanan beserta ulasan/alasan pembatalan pelanggan.
  /// Server mengembalikan stok dan mengedaluwarsakan invoice Xendit.
  Future<void> _batalkanPesanan() async {
    final pesanan = _pesanan;
    if (pesanan == null || _sedangMengirim) return;

    final alasanController = TextEditingController();
    const pilihanCepat = [
      'Ingin ubah menu atau alamat',
      'Ingin ganti metode pembayaran',
      'Menunggu terlalu lama',
      'Berubah pikiran',
    ];
    String? pilihanDipilih;

    final alasanKirim = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, perbarui) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Teks('Batalkan Pesanan?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Teks(
                  'Pesanan ini akan dibatalkan dan stok menu dikembalikan ke toko. '
                  'Berikan alasan pembatalan untuk catatan admin:',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: pilihanCepat.map((opsi) {
                    final aktif = pilihanDipilih == opsi;
                    return ChoiceChip(
                      label: Teks(opsi, style: const TextStyle(fontSize: 11.5)),
                      selected: aktif,
                      onSelected: (dipilih) {
                        perbarui(() {
                          pilihanDipilih = dipilih ? opsi : null;
                          if (dipilih) alasanController.text = opsi;
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: alasanController,
                  maxLines: 2,
                  maxLength: 500,
                  decoration: InputDecoration(
                    hintText: Bahasa.t('Tulis alasan pembatalan...'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(null),
              child: const Teks('Kembali'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: TemaWarna.merahHabis),
              onPressed: () {
                final isi = alasanController.text.trim();
                Navigator.of(dialogContext).pop(
                  isi.isEmpty ? 'Dibatalkan oleh pelanggan' : isi,
                );
              },
              child: const Teks('Ya, Batalkan'),
            ),
          ],
        ),
      ),
    );
    alasanController.dispose();

    if (alasanKirim == null || !mounted) return;

    await _ubahStatus('dibatalkan', alasanPembatalan: alasanKirim);

    if (!mounted || _pesanan?.status != 'dibatalkan') return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Teks('Pesanan berhasil dibatalkan.')),
    );
  }

  /// Membuka halaman pembayaran Xendit di dalam aplikasi (WebView). Bila
  /// tautan belum ada atau sudah kedaluwarsa, server diminta membuat invoice
  /// baru lebih dulu.
  Future<void> _bayarXendit() async {
    final pesanan = _pesanan;
    if (pesanan == null || _sedangMenyiapkanPembayaran) return;

    setState(() => _sedangMenyiapkanPembayaran = true);

    try {
      var tautan = pesanan.pembayaran?.invoiceUrl;

      if (tautan == null || tautan.isEmpty) {
        final pembayaran = await _layanan.buatPembayaran(pesanan.id);
        tautan = pembayaran.invoiceUrl;
      }

      if (tautan == null || tautan.isEmpty) {
        throw GalatApi.umum('Tautan pembayaran tidak tersedia.');
      }

      if (!mounted) return;

      final hasil = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (context) => HalamanPembayaranXendit(invoiceUrl: tautan!),
        ),
      );

      if (!mounted) return;
      await _muatRincianSenyap();

      if (!mounted) return;
      if (hasil == true) {
        tampilkanNotifikasiAtas(
          'Pembayaran Selesai',
          'Status pesanan diperbarui otomatis setelah pembayaran diterima.',
        );
      } else if (hasil == false) {
        tampilkanNotifikasiAtas(
          'Pembayaran Belum Selesai',
          'Silakan coba lagi atau pilih metode pembayaran lain.',
        );
      }
    } on GalatApi catch (g) {
      if (mounted) tampilkanGalat(context, g);
    } catch (_) {
      if (mounted) {
        tampilkanGalat(
          context,
          GalatApi.umum('Halaman pembayaran tidak dapat dibuka.'),
        );
      }
    } finally {
      if (mounted) setState(() => _sedangMenyiapkanPembayaran = false);
    }
  }

  void _konfirmasiDiterima() => _ubahStatus('selesai');

  /// Membuka titik pengiriman di aplikasi Google Maps perangkat.
  Future<void> _bukaMaps(Pesanan pesanan) async {
    if (!pesanan.punyaKoordinat) return;

    final tautan = Uri.parse(
      'https://www.google.com/maps?q=${pesanan.latitude},${pesanan.longitude}',
    );

    try {
      final dibuka = await launchUrl(
        tautan,
        mode: LaunchMode.externalApplication,
      );

      if (!dibuka && mounted) {
        tampilkanGalat(
          context,
          GalatApi.umum('Google Maps tidak dapat dibuka.'),
        );
      }
    } catch (_) {
      if (mounted) {
        tampilkanGalat(
          context,
          GalatApi.umum('Google Maps tidak dapat dibuka.'),
        );
      }
    }
  }

  /// Kembali ke Katalog dengan tumpukan rute dibersihkan (PRD 7.1).
  void _keKatalog() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const HalamanUtama()),
      (route) => false,
    );
  }

  void _keRiwayat() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const HalamanRiwayatPesanan()),
      (route) => false,
    );
  }

  void _tampilkanKonfirmasiDiterima() {
    final pesanan = _pesanan;
    if (pesanan == null) return;

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: TemaWarna.latarKartu(ctx),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: const BoxDecoration(
                color: TemaWarna.cokelatUtama,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: 36,
              ),
            ),
            const SizedBox(height: 16),
            Teks(
              'Pesanan Telah Diterima!',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: TemaWarna.teksIsi(ctx),
              ),
            ),
            const SizedBox(height: 6),
            Teks(
              'Terima kasih sudah memesan di MakanYuk!. Yuk beri bintang & foto makanan yang sudah diterima!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: TemaWarna.teksRedup(ctx)),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: TemaWarna.latarInput(ctx),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Teks(
                        pesanan.nomorPesanan,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: TemaWarna.teksIsi(ctx),
                        ),
                      ),
                      Teks(
                        '${pesanan.items.length} Menu Pilihan',
                        style: TextStyle(
                          fontSize: 12,
                          color: TemaWarna.teksRedup(ctx),
                        ),
                      ),
                    ],
                  ),
                  Teks(
                    formatRupiah(pesanan.total),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: TemaWarna.aksenHarga(ctx),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (pesanan.items.any((i) => i.produkId != null)) ...[
              TombolUtama(
                teks: 'Beri Ulasan, Bintang & Foto ★',
                warnaLatar: TemaWarna.cokelatUtama,
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await _bukaUlasanSemuaItemPesanan(pesanan);
                },
              ),
              const SizedBox(height: 10),
            ],
            TombolUtama(
              teks: 'Lihat Riwayat Pesanan',
              warnaLatar: TemaWarna.hitamTombol,
              onPressed: _keRiwayat,
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: _keKatalog,
              child: const Teks('Kembali ke Menu Utama'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _bukaUlasanSemuaItemPesanan(Pesanan pesanan) async {
    final berhasil = await tampilkanSheetUlasanPesanan(
      context: context,
      pesananId: pesanan.id,
      items: pesanan.items,
    );
    if (berhasil == true && mounted) {
      await _muatRincian();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Teks('Terima kasih! Ulasan dan foto makanan tersimpan.'),
        ),
      );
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
        title: Teks(
          'Detail Pesanan',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: TemaWarna.teksIsi(context),
          ),
        ),
        centerTitle: true,
      ),
      body: _bangunIsi(),
      bottomNavigationBar: _keadaan == KeadaanMuat.berhasil
          ? _bangunBilahBawah()
          : null,
    );
  }

  Widget _bangunIsi() {
    switch (_keadaan) {
      case KeadaanMuat.memuat:
        return const TampilanMuat(pesan: 'Memuat rincian pesanan...');

      case KeadaanMuat.galat:
        return TampilanGalat(galat: _galat, saatCobaLagi: _muatRincian);

      case KeadaanMuat.kosong:
        return TampilanKosong(
          ikon: Icons.receipt_long_outlined,
          judul: 'Pesanan Tidak Ditemukan',
          pesan:
              _galat?.pesan ??
              'Pesanan yang kamu cari tidak ada atau sudah dihapus.',
          teksAksi: 'Lihat Riwayat Pesanan',
          saatAksiDitekan: _keRiwayat,
        );

      case KeadaanMuat.berhasil:
        return _bangunIsiPesanan(_pesanan!);
    }
  }

  Widget _bangunIsiPesanan(Pesanan pesanan) {
    final langkah = _langkahStatus(pesanan.status);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        // 1. Banner status + nomor pesanan + stepper
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: TemaWarna.latarKartu(context),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _lencanaStatus(pesanan.status),
                  Teks(
                    pesanan.nomorPesanan,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: TemaWarna.teksIsi(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Teks(
                _judulStatus(pesanan.status),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: TemaWarna.teksIsi(context),
                ),
              ),
              const SizedBox(height: 4),
              Teks(
                _pesanStatus(pesanan.status),
                style: TextStyle(
                  fontSize: 13,
                  color: TemaWarna.teksRedup(context),
                ),
              ),
              const SizedBox(height: 16),
              if (pesanan.status != 'dibatalkan')
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (var i = 0; i < 4; i++)
                      _StepItem(
                        label: const [
                          'Dibuat',
                          'Diproses',
                          'Dikirim',
                          'Selesai',
                        ][i],
                        selesai: i < langkah || pesanan.status == 'selesai',
                        aktif: i == langkah && pesanan.status != 'selesai',
                      ),
                  ],
                ),
            ],
          ),
        ),

        // 1b. Ulasan Pembatalan (jika pesanan dibatalkan)
        if (pesanan.status == 'dibatalkan') ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: TemaWarna.latarBadgeMerah(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: TemaWarna.merahHabis.withAlpha(80),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.cancel_outlined,
                      size: 18,
                      color: TemaWarna.merahHabis,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Teks(
                        'Ulasan Pembatalan Pesanan',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: TemaWarna.merahHabis,
                        ),
                      ),
                    ),
                    if (pesanan.dibatalkanOleh != null)
                      Teks(
                        'Oleh: ${pesanan.dibatalkanOleh}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: TemaWarna.teksRedup(context),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Teks(
                  pesanan.alasanPembatalan ??
                      'Pesanan dibatalkan tanpa keterangan tambahan.',
                  style: TextStyle(
                    fontSize: 13,
                    color: TemaWarna.teksIsi(context),
                  ),
                ),
                if (pesanan.catatanAdminPembatalan != null &&
                    pesanan.catatanAdminPembatalan!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: TemaWarna.latarKartu(context),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Teks(
                      'Catatan Admin: ${pesanan.catatanAdminPembatalan}',
                      style: TextStyle(
                        fontSize: 12,
                        color: TemaWarna.teksRedup(context),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),

        // 2. Alamat pengiriman (label, penerima, WhatsApp, patokan, Maps)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: TemaWarna.latarKartu(context),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 20,
                    color: TemaWarna.aksenUtama(context),
                  ),
                  const SizedBox(width: 8),
                  Teks(
                    '[${pesanan.labelAlamat}]',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: TemaWarna.teksIsi(context),
                    ),
                  ),
                  const Spacer(),
                  if (pesanan.punyaKoordinat)
                    TextButton.icon(
                      onPressed: () => _bukaMaps(pesanan),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.map_outlined, size: 16),
                      label: const Teks('Maps', style: TextStyle(fontSize: 12)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Teks(
                pesanan.namaPenerima,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (pesanan.phone != null &&
                  pesanan.phone!.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                Teks(
                  pesanan.phone!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: TemaWarna.teksSekunder,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Teks(
                pesanan.alamatLengkap,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: TemaWarna.teksGelap,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 3. Info & Pelacakan Kurir (bila server mengirimkannya / sedang dikirim)
        if (pesanan.namaKurir != null ||
            pesanan.status == 'dikirim' ||
            pesanan.kurirLatitude != null) ...[
          _kartuPelacakanKurir(pesanan),
          const SizedBox(height: 14),
        ],

        // 3b. Kartu Ulasan Pesanan Selesai
        if (pesanan.status == 'selesai' &&
            pesanan.items.any((i) => i.produkId != null)) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: TemaWarna.latarAksenLembut(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: TemaWarna.aksenHarga(context).withAlpha(60),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: TemaWarna.cokelatUtama,
                  child: const Icon(
                    Icons.star_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Teks(
                        'Pesanan Sudah Diterima',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: TemaWarna.teksIsi(context),
                        ),
                      ),
                      Teks(
                        'Beri bintang & foto makanan lewat kamera.',
                        style: TextStyle(
                          fontSize: 12,
                          color: TemaWarna.teksRedup(context),
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: TemaWarna.cokelatUtama,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  onPressed: () => _bukaUlasanSemuaItemPesanan(pesanan),
                  child: const Teks(
                    'Ulas ★',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 4. Rincian item + harga saat beli (snapshot D-08)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: TemaWarna.latarKartu(context),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Teks(
                'Rincian Menu (${pesanan.items.length} Menu)',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 10),
              for (final item in pesanan.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: GambarMenu(
                            nama: item.namaProduk,
                            kategori: 'Makanan',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Teks(
                              '${item.jumlah}x ${item.namaProduk}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            if (item.varianNama != null ||
                                item.labelPedas != null)
                              Teks(
                                [
                                  if (item.varianNama != null)
                                    Bahasa.t(item.varianNama!),
                                  if (item.labelPedas != null)
                                    Bahasa.t(item.labelPedas!),
                                ].join(' • '),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                ),
                              ),
                            if (item.catatan != null &&
                                item.catatan!.trim().isNotEmpty)
                              Teks(
                                'Catatan: ${item.catatan}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontStyle: FontStyle.italic,
                                  color: Colors.grey,
                                ),
                              ),
                            if (pesanan.status == 'selesai' &&
                                item.produkId != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (item.ulasanSaya != null) ...[
                                      Row(
                                        children: [
                                          ...List.generate(
                                            5,
                                            (idx) => Icon(
                                              idx < item.ulasanSaya!.rating
                                                  ? Icons.star_rounded
                                                  : Icons.star_border_rounded,
                                              size: 15,
                                              color: Colors.amber.shade700,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          InkWell(
                                            onTap: () => _bukaDialogUlasanItem(
                                              produkId: item.produkId!,
                                              namaProduk: item.namaProduk,
                                              pesananId: pesanan.id,
                                              ratingAwal:
                                                  item.ulasanSaya!.rating,
                                              komentarAwal:
                                                  item.ulasanSaya!.komentar,
                                              fotoUrlAwal:
                                                  item.ulasanSaya!.fotoUrl,
                                              videoUrlAwal:
                                                  item.ulasanSaya!.videoUrl,
                                            ),
                                            child: Teks(
                                              'Ubah Ulasan',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: TemaWarna.aksenHarga(
                                                  context,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (item.ulasanSaya!.komentar != null &&
                                          item.ulasanSaya!.komentar!
                                              .trim()
                                              .isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 2),
                                          child: Teks(
                                            '"${item.ulasanSaya!.komentar}"',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontStyle: FontStyle.italic,
                                              color: TemaWarna.teksRedup(
                                                context,
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (item.ulasanSaya!.fotoUrl != null &&
                                          item.ulasanSaya!.fotoUrl!
                                              .isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        GestureDetector(
                                          onTap: () =>
                                              tampilkanPratinjauFotoUlasan(
                                                context,
                                                item.ulasanSaya!.fotoUrl!,
                                              ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            child: Image.network(
                                              item.ulasanSaya!.fotoUrl!,
                                              width: 64,
                                              height: 64,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (item.ulasanSaya!.videoUrl != null &&
                                          item.ulasanSaya!.videoUrl!
                                              .isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        ActionChip(
                                          avatar: const Icon(
                                            Icons.play_circle_fill_rounded,
                                            size: 16,
                                          ),
                                          label: const Teks(
                                            'Putar Video Ulasan',
                                            style: TextStyle(fontSize: 11.5),
                                          ),
                                          onPressed: () => bukaVideoUlasan(
                                            context,
                                            item.ulasanSaya!.videoUrl!,
                                          ),
                                        ),
                                      ],
                                    ] else
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        onPressed: () => _bukaDialogUlasanItem(
                                          produkId: item.produkId!,
                                          namaProduk: item.namaProduk,
                                          pesananId: pesanan.id,
                                        ),
                                        icon: const Icon(
                                          Icons.camera_alt_outlined,
                                          size: 14,
                                        ),
                                        label: const Teks(
                                          'Beri Ulasan & Foto ★',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      Teks(
                        formatRupiah(item.subtotal),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 20),
              _barisTotal(
                'Metode Pembayaran',
                pesanan.namaMetode ?? pesanan.kodeMetode,
              ),
              _barisTotal('Subtotal Produk', formatRupiah(pesanan.subtotal)),
              if (pesanan.diskon > 0)
                _barisTotal(
                  'Diskon Voucher',
                  '−${formatRupiah(pesanan.diskon)}',
                  warnaNilai: TemaWarna.hijauBuka,
                ),
              if (pesanan.ongkosKirim != null)
                _barisTotal('Ongkos Kirim', formatRupiah(pesanan.ongkosKirim!)),
              _barisTotal(
                'Total Pembayaran',
                formatRupiah(pesanan.total),
                tebal: true,
              ),
              if (pesanan.poinDiberikan > 0) ...[
                const Divider(height: 20),
                _barisTotal(
                  'Poin Reward Didapat',
                  '+${pesanan.poinDiberikan} poin',
                  warnaNilai: TemaWarna.cokelatKaramel,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  double? _ambilKoordinat(dynamic nilai) {
    if (nilai is num) return nilai.toDouble();
    return double.tryParse(nilai?.toString() ?? '');
  }

  List<LatLng> _bacaPolyline(dynamic data) {
    if (data is! List) return const [];
    final hasil = <LatLng>[];
    for (final item in data) {
      if (item is! Map) continue;
      final lat = _ambilKoordinat(item['latitude'] ?? item['lat']);
      final lng = _ambilKoordinat(
        item['longitude'] ?? item['lng'] ?? item['lon'],
      );
      if (lat == null || lng == null || !lat.isFinite || !lng.isFinite) {
        continue;
      }
      hasil.add(LatLng(lat, lng));
    }
    return hasil;
  }

  Widget _kartuPelacakanKurir(Pesanan pesanan) {
    final namaPetugas =
        _tracking?['kurir_nama_petugas']?.toString() ??
        pesanan.kurirNamaPetugas ??
        pesanan.namaKurir ??
        'Kurir Toko';
    final telepon =
        _tracking?['kurir_telepon']?.toString() ?? pesanan.kurirTelepon;
    final estimasi =
        (_tracking?['estimasi_tiba_menit'] is num
            ? (_tracking!['estimasi_tiba_menit'] as num).toInt()
            : null) ??
        pesanan.estimasiTibaMenit;

    final kurirLat =
        _ambilKoordinat(_tracking?['kurir_latitude']) ?? pesanan.kurirLatitude;
    final kurirLng =
        _ambilKoordinat(_tracking?['kurir_longitude']) ?? pesanan.kurirLongitude;
    final tujuanLat =
        _ambilKoordinat(_tracking?['tujuan_latitude']) ?? pesanan.latitude;
    final tujuanLng =
        _ambilKoordinat(_tracking?['tujuan_longitude']) ?? pesanan.longitude;
    final tokoLat =
        _ambilKoordinat(_tracking?['toko_latitude']) ?? pesanan.tokoLatitude;
    final tokoLng =
        _ambilKoordinat(_tracking?['toko_longitude']) ?? pesanan.tokoLongitude;
    final jarakKurirKm =
        _ambilKoordinat(_tracking?['jarak_kurir_ke_tujuan_km']) ??
        pesanan.jarakKurirKeTujuanKm;
    final jarakTokoKm =
        _ambilKoordinat(_tracking?['jarak_toko_ke_tujuan_km']) ??
        pesanan.jarakTokoKeTujuanKm;

    final pusatLat = kurirLat ?? tujuanLat ?? tokoLat;
    final pusatLng = kurirLng ?? tujuanLng ?? tokoLng;

    final ruteKurir = _bacaPolyline(_tracking?['rute_kurir_ke_tujuan']);
    final ruteToko = _bacaPolyline(_tracking?['rute_toko_ke_tujuan']);
    final List<LatLng> rutePoints;
    if (ruteKurir.length >= 2) {
      rutePoints = ruteKurir;
    } else if (ruteToko.length >= 2) {
      rutePoints = ruteToko;
    } else {
      rutePoints = <LatLng>[
        if (tokoLat != null && tokoLng != null) LatLng(tokoLat, tokoLng),
        if (kurirLat != null && kurirLng != null) LatLng(kurirLat, kurirLng),
        if (tujuanLat != null && tujuanLng != null)
          LatLng(tujuanLat, tujuanLng),
      ];
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: TemaWarna.latarChip(context),
                child: Icon(
                  Icons.delivery_dining_rounded,
                  color: TemaWarna.aksenUtama(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Teks(
                      '$namaPetugas • Kurir Toko',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: TemaWarna.teksIsi(context),
                      ),
                    ),
                    if (pesanan.wilayahKurir != null &&
                        pesanan.wilayahKurir!.isNotEmpty)
                      Teks(
                        pesanan.wilayahKurir!,
                        style: TextStyle(
                          fontSize: 12,
                          color: TemaWarna.teksRedup(context),
                        ),
                      ),
                    if (estimasi != null)
                      Teks(
                        'Estimasi tiba dalam $estimasi menit',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: TemaWarna.aksenHarga(context),
                        ),
                      ),
                    if (jarakKurirKm != null || jarakTokoKm != null)
                      Teks(
                        [
                          if (jarakKurirKm != null)
                            'Sisa jarak kurir ke tujuan ${jarakKurirKm.toStringAsFixed(1)} km',
                          if (jarakTokoKm != null)
                            'Jarak toko ke tujuan ${jarakTokoKm.toStringAsFixed(1)} km',
                        ].join(' • '),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: TemaWarna.teksRedup(context),
                        ),
                      ),
                    if (kurirLat != null && kurirLng != null)
                      Teks(
                        'Koordinat kurir: ${kurirLat.toStringAsFixed(5)}, ${kurirLng.toStringAsFixed(5)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: TemaWarna.teksRedup(context),
                        ),
                      ),
                  ],
                ),
              ),
              if (telepon != null && telepon.trim().isNotEmpty)
                IconButton(
                  tooltip: Bahasa.t('Hubungi kurir'),
                  onPressed: () {
                    final uri = Uri(scheme: 'tel', path: telepon.trim());
                    launchUrl(uri);
                  },
                  icon: const Icon(
                    Icons.call_rounded,
                    color: TemaWarna.hijauBuka,
                  ),
                ),
            ],
          ),
          if (pusatLat != null &&
              pusatLng != null &&
              pusatLat.isFinite &&
              pusatLng.isFinite) ...[
            const SizedBox(height: 12),
            PetaLokasi(
              tinggi: 165,
              initialCenter: LatLng(pusatLat, pusatLng),
              initialZoom: 14,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
              ),
              children: [
                if (rutePoints.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: rutePoints,
                        color: TemaWarna.cokelatUtama,
                        strokeWidth: 3.5,
                        borderStrokeWidth: 1.5,
                        borderColor: Colors.white,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    if (tokoLat != null && tokoLng != null)
                      Marker(
                        point: LatLng(tokoLat, tokoLng),
                        width: 34,
                        height: 34,
                        child: const Icon(
                          Icons.storefront_rounded,
                          color: TemaWarna.cokelatPekat,
                          size: 28,
                        ),
                      ),
                    if (kurirLat != null && kurirLng != null)
                      Marker(
                        point: LatLng(kurirLat, kurirLng),
                        width: 38,
                        height: 38,
                        child: const Icon(
                          Icons.delivery_dining_rounded,
                          color: TemaWarna.cokelatUtama,
                          size: 32,
                        ),
                      ),
                    if (tujuanLat != null && tujuanLng != null)
                      Marker(
                        point: LatLng(tujuanLat, tujuanLng),
                        width: 34,
                        height: 34,
                        child: const Icon(
                          Icons.location_on_rounded,
                          color: TemaWarna.hijauBuka,
                          size: 30,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            if (kurirLat != null && kurirLng != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    final uri = Uri.parse(
                      'https://www.google.com/maps?q=$kurirLat,$kurirLng',
                    );
                    launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                  icon: const Icon(Icons.my_location_rounded, size: 16),
                  label: const Teks(
                    'Buka Koordinat Kurir',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _bukaDialogUlasanItem({
    required int produkId,
    required String namaProduk,
    required int pesananId,
    int ratingAwal = 5,
    String? komentarAwal,
    String? fotoUrlAwal,
    String? videoUrlAwal,
  }) async {
    final berhasil = await tampilkanSheetUlasanProduk(
      context: context,
      produkId: produkId,
      namaProduk: namaProduk,
      pesananId: pesananId,
      ratingAwal: ratingAwal,
      komentarAwal: komentarAwal,
      fotoUrlAwal: fotoUrlAwal,
      videoUrlAwal: videoUrlAwal,
    );

    if (berhasil == true && mounted) {
      await _muatRincian();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Teks('Ulasan & foto untuk $namaProduk tersimpan.'),
        ),
      );
    }
  }

  Widget _barisTotal(
    String label,
    String nilai, {
    bool tebal = false,
    Color? warnaNilai,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Teks(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: tebal ? FontWeight.w700 : FontWeight.w400,
                color: tebal
                    ? TemaWarna.teksIsi(context)
                    : TemaWarna.teksRedup(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Teks(
              nilai,
              textAlign: TextAlign.right,
              softWrap: true,
              style: TextStyle(
                fontSize: tebal ? 15 : 13,
                fontWeight: tebal ? FontWeight.w800 : FontWeight.w600,
                color:
                    warnaNilai ??
                    (tebal
                        ? TemaWarna.aksenHarga(context)
                        : TemaWarna.teksIsi(context)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lencanaStatus(String status) {
    final (warna, teks) = switch (status) {
      'selesai' => (TemaWarna.latarBadgeHijau(context), '● Selesai'),
      'dibatalkan' => (TemaWarna.latarBadgeMerah(context), '● Dibatalkan'),
      'dibayar' || 'diproses' || 'dikirim' => (
        TemaWarna.latarBadgeHijau(context),
        '● ${_judulStatus(status)}',
      ),
      _ => (TemaWarna.latarAksenLembut(context), '● ${_judulStatus(status)}'),
    };

    final warnaTeks = switch (status) {
      'selesai' || 'dibayar' || 'diproses' || 'dikirim' => TemaWarna.hijauBuka,
      'dibatalkan' => TemaWarna.merahHabis,
      _ => const Color(0xFFE67E22),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: warna,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Teks(
        teks,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: warnaTeks,
        ),
      ),
    );
  }

  /// Posisi stepper: 0 Dibuat, 1 Diproses, 2 Dikirim, 3 Selesai.
  int _langkahStatus(String status) => switch (status) {
    'menunggu_pembayaran' || 'menunggu_konfirmasi' => 0,
    'dibayar' || 'diproses' => 1,
    'dikirim' => 2,
    'selesai' => 3,
    _ => 0,
  };

  String _judulStatus(String status) => switch (status) {
    'menunggu_pembayaran' => 'Menunggu Pembayaran',
    'menunggu_konfirmasi' => 'Menunggu Konfirmasi',
    'dibayar' => 'Sudah Dibayar',
    'diproses' => 'Sedang Diracik',
    'dikirim' => 'Dalam Pengiriman',
    'selesai' => 'Pesanan Selesai',
    'dibatalkan' => 'Pesanan Dibatalkan',
    _ => status,
  };

  String _pesanStatus(String status) => switch (status) {
    'menunggu_pembayaran' =>
      'Selesaikan pembayaran di halaman aman Xendit, lalu kembali ke aplikasi.',
    'menunggu_konfirmasi' => 'Pembayaran sedang diverifikasi oleh toko.',
    'dibayar' => 'Pembayaran diterima, pesanan segera diracik.',
    'diproses' => 'Pesanan sedang disiapkan di dapur toko.',
    'dikirim' => 'Kurir internal sedang membawa pesananmu.',
    'selesai' => 'Pesanan sudah diterima. Terima kasih!',
    'dibatalkan' => 'Pesanan ini dibatalkan dan tidak akan diproses.',
    _ => '',
  };

  Widget _bangunBilahBawah() {
    final pesanan = _pesanan;
    if (pesanan == null) return const SizedBox.shrink();

    final bool sedangProses = _sedangMengirim || _sedangMenyiapkanPembayaran;
    final bool bisaBayar =
        pesanan.status == 'menunggu_pembayaran' && !sedangProses;
    final bool bisaTerima = pesanan.status == 'dikirim' && !sedangProses;
    // Pelanggan hanya boleh membatalkan pesanan yang belum dibayar. Setelah
    // pembayaran masuk (`menunggu_konfirmasi`), pembatalan ditangani admin
    // lewat panel agar pengembalian dana tidak terlewat.
    final bool bisaBatal = pesanan.status == 'menunggu_pembayaran';

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
      decoration: BoxDecoration(
        color: TemaWarna.latarPermukaan(context),
        border: Border(top: BorderSide(color: TemaWarna.garisBatas(context))),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (bisaBayar)
              TombolUtama(
                teks: 'Bayar Sekarang • ${formatRupiah(pesanan.total)}',
                warnaLatar: TemaWarna.cokelatUtama,
                sedangMemuat: _sedangMenyiapkanPembayaran,
                onPressed: _bayarXendit,
              )
            else if (bisaTerima)
              TombolUtama(
                teks: 'Konfirmasi Pesanan Diterima',
                warnaLatar: TemaWarna.cokelatUtama,
                sedangMemuat: _sedangMengirim,
                onPressed: _konfirmasiDiterima,
              )
            else if (pesanan.status == 'selesai') ...[
              if (pesanan.items.any((i) => i.produkId != null)) ...[
                TombolUtama(
                  teks: 'Ulasan, Bintang & Foto Makanan ★',
                  warnaLatar: TemaWarna.cokelatUtama,
                  onPressed: () => _bukaUlasanSemuaItemPesanan(pesanan),
                ),
                const SizedBox(height: 8),
              ],
              TombolUtama(
                teks: 'Kembali ke Menu Utama',
                warnaLatar: TemaWarna.hitamTombol,
                onPressed: _keKatalog,
              ),
            ] else if (pesanan.status == 'dibatalkan')
              TombolUtama(
                teks: 'Kembali ke Menu Utama',
                warnaLatar: TemaWarna.hitamTombol,
                onPressed: _keKatalog,
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                decoration: BoxDecoration(
                  color: TemaWarna.cokelatMuda,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Teks(
                    _judulStatus(pesanan.status),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            if (bisaBatal) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: sedangProses ? null : _batalkanPesanan,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Teks('Batalkan Pesanan'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TemaWarna.merahHabis,
                    side: const BorderSide(color: TemaWarna.merahHabis),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StepItem extends StatelessWidget {
  final String label;
  final bool selesai;
  final bool aktif;

  const _StepItem({
    required this.label,
    required this.selesai,
    this.aktif = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: selesai
              ? (aktif ? TemaWarna.cokelatUtama : Colors.green)
              : TemaWarna.garisBatas(context),
          child: Icon(
            selesai ? Icons.check : Icons.circle,
            size: 14,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Teks(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: aktif ? FontWeight.bold : FontWeight.normal,
            color: aktif
                ? TemaWarna.aksenHarga(context)
                : TemaWarna.teksRedup(context),
          ),
        ),
      ],
    );
  }
}
