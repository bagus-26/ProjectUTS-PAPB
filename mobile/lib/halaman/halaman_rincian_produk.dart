import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../model/produk.dart';
import '../pengelola/pengelola_keranjang.dart';
import '../umum/keadaan_muat.dart';
import '../umum/tema_warna.dart';
import '../umum/format_rupiah.dart';
import '../umum/galat_ui.dart';
import '../widget/pemilih_jumlah.dart';
import '../widget/tombol_utama.dart';
import '../widget/gambar_menu.dart';
import '../widget/tampilan_galat.dart';
import '../widget/tampilan_kosong.dart';
import '../widget/tampilan_muat.dart';
import 'halaman_menu_favorit.dart';
import '../umum/bahasa.dart';

/// Halaman Rincian Produk (Kelompok 1: Makanan & Minuman Siap Saji)
/// Menampilkan detail produk lengkap, varian porsi, tingkat kepedasan,
/// catatan per item, dan pemilih kuantitas sesuai UI MakanYuk!.
class HalamanRincianProduk extends StatefulWidget {
  final Produk produk;

  const HalamanRincianProduk({super.key, required this.produk});

  @override
  State<HalamanRincianProduk> createState() => _HalamanRincianProdukState();
}

class _HalamanRincianProdukState extends State<HalamanRincianProduk> {
  final LayananApi _layanan = LayananApi();
  final TextEditingController _catatanController = TextEditingController();

  /// Data produk. Bisa diperbarui dari `GET /api/produk/{id}` (PRD 7.1).
  late Produk _produk;

  /// 4 keadaan layar eksplisit (PRD 7.2).
  KeadaanMuat _keadaan = KeadaanMuat.memuat;
  GalatApi? _galat;

  late String _porsiTerpilih;
  String _tingkatPedasTerpilih = 'tidak_pedas';
  int _jumlah = 1;
  bool _sedangMenambah = false;
  List<Map<String, dynamic>> _ulasan = const [];
  double _ratingRataRata = 0.0;
  int _jumlahUlasan = 0;
  bool _sedangMemuatUlasan = false;

  @override
  void initState() {
    super.initState();
    _produk = widget.produk;
    _ratingRataRata = _produk.ratingRataRata;
    _jumlahUlasan = _produk.jumlahUlasan;
    // Inisialisasi atribut khas domain kelompok 1
    _porsiTerpilih = _produk.varianPorsi.isNotEmpty
        ? _produk.varianPorsi.first
        : 'Reguler';

    // Sumber data resmi halaman ini adalah server (PRD 7.1: GET /produk/{id}),
    // objek dari Katalog hanya dipakai agar layar tidak kosong saat memuat.
    _muatRincian();
    _muatUlasan();
  }

  @override
  void dispose() {
    _catatanController.dispose();
    super.dispose();
  }

  /// `GET /api/produk/{id}` — menyegarkan atribut, varian, stok, dan status.
  /// 404 dipetakan ke keadaan `kosong`, galat lain ke `galat` + coba lagi
  /// (matriks penanganan galat PRD Bagian 7.3).
  Future<void> _muatRincian() async {
    setState(() {
      _keadaan = KeadaanMuat.memuat;
      _galat = null;
    });

    try {
      final hasil = await _layanan.ambilRincianProduk(_produk.id);
      if (!mounted) return;

      setState(() {
        _produk = hasil;
        // Pilihan porsi bisa saja tidak ada lagi pada data terbaru
        if (hasil.varianPorsi.isNotEmpty &&
            !hasil.varianPorsi.contains(_porsiTerpilih)) {
          _porsiTerpilih = hasil.varianPorsi.first;
        }
        _keadaan = KeadaanMuat.berhasil;
      });
    } on GalatApi catch (galat) {
      if (!mounted) return;
      setState(() {
        _galat = galat;
        _keadaan = galat.jenis == JenisGalat.tidakDitemukan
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

  Future<void> _muatUlasan() async {
    if (_sedangMemuatUlasan) return;
    setState(() => _sedangMemuatUlasan = true);
    try {
      final hasil = await _layanan.ambilUlasanProduk(_produk.id);
      if (!mounted) return;
      final daftarRaw = hasil['ulasan'];
      final daftar = daftarRaw is List
          ? daftarRaw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList(growable: false)
          : const <Map<String, dynamic>>[];
      setState(() {
        _ratingRataRata = (hasil['rating_rata_rata'] is num)
            ? (hasil['rating_rata_rata'] as num).toDouble()
            : double.tryParse(hasil['rating_rata_rata']?.toString() ?? '') ??
                _ratingRataRata;
        _jumlahUlasan = hasil['jumlah_ulasan'] is int
            ? hasil['jumlah_ulasan'] as int
            : int.tryParse(hasil['jumlah_ulasan']?.toString() ?? '') ??
                daftar.length;
        _ulasan = daftar;
      });
    } catch (_) {
      // Abaikan galat memuat ulasan agar detail produk tetap tampil.
    } finally {
      if (mounted) {
        setState(() => _sedangMemuatUlasan = false);
      }
    }
  }

  Future<void> _bukaDialogUlasan() async {
    int ratingDipilih = 5;
    final komentarController = TextEditingController();
    bool sedangKirim = false;
    String? galatForm;

    final berhasil = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, perbarui) => AlertDialog(
          title: Teks('Ulas ${_produk.nama}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Teks('Pilih rating bintang:'),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final nilai = index + 1;
                  return IconButton(
                    onPressed: sedangKirim
                        ? null
                        : () => perbarui(() => ratingDipilih = nilai),
                    icon: Icon(
                      nilai <= ratingDipilih
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: Colors.amber.shade700,
                      size: 32,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: komentarController,
                maxLines: 3,
                maxLength: 500,
                decoration: InputDecoration(
                  hintText: Bahasa.t('Ceritakan rasa, porsi, atau kualitasnya...'),
                  errorText: galatForm == null ? null : Bahasa.t(galatForm!),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed:
                  sedangKirim ? null : () => Navigator.of(ctx).pop(false),
              child: const Teks('Batal'),
            ),
            FilledButton(
              onPressed: sedangKirim
                  ? null
                  : () async {
                      perbarui(() {
                        sedangKirim = true;
                        galatForm = null;
                      });
                      try {
                        await _layanan.kirimUlasanProduk(
                          produkId: _produk.id,
                          rating: ratingDipilih,
                          komentar: komentarController.text,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } on GalatApi catch (g) {
                        perbarui(() {
                          sedangKirim = false;
                          galatForm = g.pesan;
                        });
                      } catch (_) {
                        perbarui(() {
                          sedangKirim = false;
                          galatForm = 'Gagal mengirim ulasan.';
                        });
                      }
                    },
              child: Teks(sedangKirim ? 'Mengirim...' : 'Kirim Ulasan'),
            ),
          ],
        ),
      ),
    );
    komentarController.dispose();

    if (berhasil == true && mounted) {
      await _muatUlasan();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Teks('Terima kasih! Ulasan kamu tersimpan.')),
      );
    }
  }

  /// Tambahan harga varian yang sedang dipilih (lookup, **bukan** aritmetika
  /// uang — penjumlahan `harga + tambahan` dilakukan server, PRD Bagian 6
  /// langkah 2f & PM-10).
  int get _tambahanTerpilih =>
      _produk.tambahanHargaVarian(_porsiTerpilih);

  /// Mengirim permintaan penambahan item ke server (POST /api/keranjang)
  Future<void> _tambahKeKeranjang() async {
    if (!_produk.dapatDipesan) return;

    setState(() {
      _sedangMenambah = true;
    });

    try {
      await context.read<PengelolaKeranjang>().tambahItem(
        produkId: _produk.id,
        jumlah: _jumlah,
        varianId: _produk.idVarian(_porsiTerpilih),
        tingkatPedas: _produk.bisaPedas ? _tingkatPedasTerpilih : null,
        catatan: _catatanController.text.trim(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: TemaWarna.hitamTombol,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 100),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.greenAccent),
              const SizedBox(width: 12),
              Expanded(
                child: Teks(
                  '${_produk.nama} berhasil ditambahkan!',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            label: 'OK',
            textColor: Colors.white,
            onPressed: () {},
          ),
        ),
      );

      Navigator.of(context).pop(true);
    } on GalatApi catch (galat) {
      if (!mounted) return;
      // 409/422 tampil inline di layar yang sama, tanpa pindah halaman (PRD 7.3)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: TemaWarna.merahHabis,
          duration: const Duration(seconds: 4),
          content: Teks(pesanGalat(galat)),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Teks(
            'Gagal menambahkan item ke keranjang. Silakan coba lagi.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _sedangMenambah = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Empat keadaan layar eksplisit (PRD 7.2)
    switch (_keadaan) {
      case KeadaanMuat.memuat:
        return _layarPendukung(
          const TampilanMuat(pesan: 'Memuat rincian menu...'),
        );

      case KeadaanMuat.galat:
        return _layarPendukung(
          TampilanGalat(galat: _galat, saatCobaLagi: _muatRincian),
        );

      case KeadaanMuat.kosong:
        // 404 dipetakan ke keadaan kosong, bukan galat (PRD 7.3)
        return _layarPendukung(
          TampilanKosong(
            judul: 'Menu Tidak Ditemukan',
            pesan: _galat?.pesan ??
                'Menu yang kamu cari tidak tersedia atau sudah dihapus.',
            teksAksi: 'Kembali',
            saatAksiDitekan: () => Navigator.of(context).pop(),
          ),
        );

      case KeadaanMuat.berhasil:
        return _bangunIsi(context);
    }
  }

  /// Layar sederhana (app bar + body) untuk keadaan memuat, galat, dan kosong.
  Widget _layarPendukung(Widget isi) {
    return Scaffold(
      backgroundColor: TemaWarna.latarPutih,
      appBar: AppBar(
        backgroundColor: TemaWarna.latarPutih,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: TemaWarna.teksUtama,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: isi,
    );
  }

  Widget _bangunIsi(BuildContext context) {
    final bool siapPesan = _produk.dapatDipesan;
    final bool isFavorit = FavoritLokal.berisi(_produk.id);
    return Scaffold(
      backgroundColor: TemaWarna.latarHalaman(context),
      body: CustomScrollView(
        slivers: [
          // AppBar dengan gambar besar produk dan tombol kembali + favorit
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            backgroundColor: TemaWarna.latarChip(context),
            elevation: 0,
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: TemaWarna.latarKartu(context).withAlpha(220),
                child: IconButton(
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    color: TemaWarna.teksIsi(context),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: CircleAvatar(
                  backgroundColor: TemaWarna.latarKartu(context).withAlpha(220),
                  child: IconButton(
                    icon: Icon(
                      isFavorit ? Icons.favorite : Icons.favorite_border,
                      color: isFavorit ? Colors.red : TemaWarna.teksIsi(context),
                    ),
                    onPressed: () {
                      setState(() {
                        FavoritLokal.alihkan(_produk.toJson());
                      });
                    },
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: GambarMenu(
                nama: _produk.nama,
                kategori: _produk.kategori,
                gambarUrl: _produk.gambarUrl,
              ),
            ),
          ),

          // Konten Rincian
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Nama Produk & Harga (design Figma: nama di atas, harga di bawahnya)
                  Teks(
                    _produk.nama,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: TemaWarna.teksIsi(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Teks(
                    _jumlah > 1
                        ? '${formatRupiah(_produk.harga)} × $_jumlah'
                        : formatRupiah(_produk.harga),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: TemaWarna.aksenHarga(context),
                    ),
                  ),
                  // Tambahan varian ditampilkan terpisah, TANPA dijumlahkan
                  // ke harga dasar (aritmetika uang dilarang di Dart — PM-10;
                  // subtotal resmi dibaca dari ringkasan server)
                  if (_tambahanTerpilih > 0) ...[
                    const SizedBox(height: 2),
                    Teks(
                      '+ ${formatRupiah(_tambahanTerpilih)} — varian '
                      '$_porsiTerpilih'
                      '${_jumlah > 1 ? ' × $_jumlah' : ''}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: TemaWarna.aksenUtama(context),
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),

                  // Waktu Persiapan (atribut khas domain), Rating & Status Stok
                  Row(
                    children: [
                      if (_produk.waktuPersiapanMenit > 0) ...[
                        Icon(
                          Icons.schedule_rounded,
                          color: TemaWarna.teksRedup(context),
                          size: 18,
                        ),
                        const SizedBox(width: 4),
                        Teks(
                          'Disiapkan ${_produk.waktuPersiapanMenit} menit',
                          style: TextStyle(
                            fontSize: 13,
                            color: TemaWarna.teksRedup(context),
                          ),
                        ),
                      ],
                      if (_jumlahUlasan > 0) ...[
                        if (_produk.waktuPersiapanMenit > 0)
                          const SizedBox(width: 10),
                        Icon(
                          Icons.star_rounded,
                          color: Colors.amber.shade700,
                          size: 18,
                        ),
                        const SizedBox(width: 3),
                        Teks(
                          '${_ratingRataRata.toStringAsFixed(1)} ($_jumlahUlasan)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: TemaWarna.teksIsi(context),
                          ),
                        ),
                      ],
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: siapPesan
                              ? TemaWarna.latarBadgeHijau(context)
                              : TemaWarna.latarBadgeMerah(context),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Teks(
                          siapPesan
                              ? 'Stok: ${_produk.stok}'
                              : 'Tidak Tersedia',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: siapPesan
                                ? TemaWarna.hijauBuka
                                : TemaWarna.merahHabis,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Deskripsi Produk (Boleh null sesuai spesifikasi)
                  Teks(
                    _produk.deskripsi ?? 'Sajian lezat dibuat dari bahan pilihan bermutu tinggi, siap menemani harimu.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: TemaWarna.teksRedup(context),
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Divider(color: TemaWarna.garisBatas(context)),
                  ),

                  // 1. Pilihan Ukuran / Varian Porsi (Khas Domain 1)
                  Teks(
                    'Ukuran',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: TemaWarna.teksIsi(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    children: _produk.varianPorsi.map((porsi) {
                      final bool isDipilih = _porsiTerpilih == porsi;
                      final tambahanHarga = _produk.tambahanHargaVarian(
                        porsi,
                      );

                      return ChoiceChip(
                        label: Teks(
                          tambahanHarga > 0
                              ? '$porsi +${formatRupiah(tambahanHarga)}'
                              : porsi,
                        ),
                        selected: isDipilih,
                        onSelected: siapPesan
                            ? (selected) {
                                if (selected) {
                                  setState(() => _porsiTerpilih = porsi);
                                }
                              }
                            : null,
                        selectedColor: TemaWarna.cokelatUtama,
                        backgroundColor: TemaWarna.latarInput(context),
                        labelStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDipilih
                              ? Colors.white
                              : TemaWarna.teksIsi(context),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isDipilih
                                ? TemaWarna.cokelatUtama
                                : TemaWarna.garisBatas(context),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 24),

                  // 2. Pilihan Tingkat Kepedasan / Rasa (Khas Domain 1)
                  if (_produk.bisaPedas) ...[
                    Teks(
                      'Tingkat Kepedasan',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: TemaWarna.teksIsi(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children:
                          const {
                            'tidak_pedas': 'Tidak Pedas',
                            'sedang': 'Sedang',
                            'pedas': 'Pedas',
                            'sangat_pedas': 'Sangat Pedas',
                          }.entries.map((opsi) {
                            final isDipilih = _tingkatPedasTerpilih == opsi.key;

                            return ChoiceChip(
                              label: Teks(opsi.value),
                              selected: isDipilih,
                              onSelected: siapPesan
                                  ? (selected) {
                                      if (selected) {
                                        setState(() {
                                          _tingkatPedasTerpilih = opsi.key;
                                        });
                                      }
                                    }
                                  : null,
                              selectedColor: TemaWarna.cokelatUtama,
                              backgroundColor: TemaWarna.latarInput(context),
                              labelStyle: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isDipilih
                                    ? Colors.white
                                    : TemaWarna.teksIsi(context),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: isDipilih
                                      ? TemaWarna.cokelatUtama
                                      : TemaWarna.garisBatas(context),
                                ),
                              ),
                            );
                          }).toList(),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // 3. Catatan Pesanan Per Item (Khas Domain 1)
                  Teks(
                    'Catatan Tambahan',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: TemaWarna.teksIsi(context),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: TemaWarna.latarKartu(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: TemaWarna.garisBatas(context)),
                    ),
                    child: TextField(
                      controller: _catatanController,
                      maxLines: 3,
                      maxLength: 120,
                      style: TextStyle(
                        fontSize: 14,
                        color: TemaWarna.teksIsi(context),
                      ),
                      decoration: InputDecoration(
                        filled: false,
                        hintText: Bahasa.t('Contoh: tanpa es, gula pisah, atau sambal jangan terlalu pedas...'),
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: TemaWarna.teksRedup(context),
                        ),
                        contentPadding: const EdgeInsets.all(14),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Divider(color: TemaWarna.garisBatas(context)),
                  ),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Teks(
                            'Ulasan Pelanggan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: TemaWarna.teksIsi(context),
                            ),
                          ),
                          Teks(
                            _jumlahUlasan > 0
                                ? 'Rata-rata ${_ratingRataRata.toStringAsFixed(1)} dari $_jumlahUlasan ulasan'
                                : 'Belum ada ulasan',
                            style: TextStyle(
                              fontSize: 12,
                              color: TemaWarna.teksRedup(context),
                            ),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: _bukaDialogUlasan,
                        icon: const Icon(Icons.rate_review_outlined, size: 18),
                        label: const Teks('Tulis Ulasan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_sedangMemuatUlasan)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  else if (_ulasan.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: TemaWarna.latarKartu(context),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: TemaWarna.garisBatas(context)),
                      ),
                      child: Teks(
                        'Jadilah yang pertama memberikan ulasan untuk menu ini.',
                        style: TextStyle(
                          fontSize: 13,
                          color: TemaWarna.teksRedup(context),
                        ),
                      ),
                    )
                  else
                    Column(
                      children: _ulasan.take(5).map((item) {
                        final rating = (item['rating'] is num)
                            ? (item['rating'] as num).toInt()
                            : int.tryParse(item['rating']?.toString() ?? '') ??
                                5;
                        final komentar =
                            item['komentar']?.toString().trim() ?? '';
                        final nama =
                            item['pelanggan_nama']?.toString() ?? 'Pelanggan';
                        return Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: TemaWarna.latarKartu(context),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: TemaWarna.garisBatas(context),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Teks(
                                      nama,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: TemaWarna.teksIsi(context),
                                      ),
                                    ),
                                  ),
                                  ...List.generate(
                                    5,
                                    (idx) => Icon(
                                      idx < rating
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      size: 16,
                                      color: Colors.amber.shade700,
                                    ),
                                  ),
                                ],
                              ),
                              if (komentar.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Teks(
                                  komentar,
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.4,
                                    color: TemaWarna.teksRedup(context),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }).toList(growable: false),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),

      // Bilah Aksi Bawah: Pemilih Jumlah & Tombol Tambah ke Keranjang
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: TemaWarna.latarPermukaan(context),
          border: Border(top: BorderSide(color: TemaWarna.garisBatas(context))),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 10,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              // Pemilih Jumlah (-) 1 (+)
              // Sengaja TIDAK dibatasi stok dari sisi Flutter: server yang
              // memutuskan, sehingga 409 `stok_kurang` bisa didemokan (PRD 7.1).
              PemilihJumlah(
                nilai: _jumlah,
                max: 99,
                saatBerubah: siapPesan
                    ? (baru) {
                        setState(() => _jumlah = baru);
                      }
                    : (_) {},
              ),
              const SizedBox(width: 14),
              // Tombol Tambah ke Keranjang
              Expanded(
                child: TombolUtama(
                  teks: siapPesan ? 'Tambah ke Keranjang' : 'Stok Habis',
                  warnaLatar: siapPesan
                      ? TemaWarna.cokelatUtama
                      : Colors.grey.shade400,
                  sedangMemuat: _sedangMenambah,
                  onPressed: siapPesan ? _tambahKeKeranjang : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

}
