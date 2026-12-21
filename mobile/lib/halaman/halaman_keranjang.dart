import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../layanan/galat_api.dart';
import '../model/item_keranjang.dart';
import '../model/produk.dart';
import '../pengelola/pengelola_keranjang.dart';
import '../umum/keadaan_muat.dart';
import '../umum/tema_warna.dart';
import '../umum/format_rupiah.dart';
import '../widget/pemilih_jumlah.dart';
import '../widget/tampilan_galat.dart';
import '../widget/tampilan_kosong.dart';
import '../widget/tampilan_muat.dart';
import '../widget/tombol_utama.dart';
import '../widget/gambar_menu.dart';
import '../umum/galat_ui.dart';
import 'halaman_checkout.dart';
import 'halaman_rincian_produk.dart';
import '../umum/bahasa.dart';

/// Halaman Keranjang Belanja (Kelompok 1: MakanYuk!)
///
/// Seluruh perubahan dikerjakan oleh server (PRD 7.1 & A5-02):
/// `GET/PUT/DELETE /api/keranjang`. Subtotal **selalu** berasal dari
/// `ringkasan.subtotal` respons server — tidak pernah dihitung di Dart
/// (pagar pengaman PRD Bagian 4.3 butir 1).
class HalamanKeranjang extends StatefulWidget {
  final VoidCallback? saatPilihMenu;

  const HalamanKeranjang({super.key, this.saatPilihMenu});

  @override
  State<HalamanKeranjang> createState() => _HalamanKeranjangState();
}

class _HalamanKeranjangState extends State<HalamanKeranjang> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _muatKeranjang();
    });
  }

  /// `GET /api/keranjang` — daftar item, jumlah item, dan subtotal dari server
  /// melalui `PengelolaKeranjang` (`CartProvider`).
  Future<void> _muatKeranjang({bool tampilkanMemuat = true}) async {
    await context.read<PengelolaKeranjang>().segarkan(
      tampilkanMemuat: tampilkanMemuat,
    );
  }

  /// `PUT /api/keranjang/{id}` — ubah jumlah lalu muat ulang lewat Provider.
  Future<void> _ubahJumlah(ItemKeranjang item, int jumlahBaru) async {
    final keranjang = context.read<PengelolaKeranjang>();
    if (keranjang.sedangMemproses(item.id) || jumlahBaru == item.jumlah) return;

    try {
      await keranjang.ubahJumlah(item, jumlahBaru);
    } on GalatApi catch (g) {
      if (!mounted) return;
      tampilkanGalat(context, g);
    } catch (_) {
      if (!mounted) return;
      tampilkanGalat(context, GalatApi.umum());
    }
  }

  /// `DELETE /api/keranjang/{id}` — hapus item lalu muat ulang lewat Provider.
  Future<void> _hapusItem(ItemKeranjang item) async {
    final keranjang = context.read<PengelolaKeranjang>();
    if (keranjang.sedangMemproses(item.id)) return;

    try {
      await keranjang.hapusItem(item);
    } on GalatApi catch (g) {
      if (!mounted) return;
      tampilkanGalat(context, g);
    } catch (_) {
      if (!mounted) return;
      tampilkanGalat(context, GalatApi.umum());
    }
  }

  /// Membuka halaman rincian menu yang diklik dari keranjang.
  ///
  /// Rute baru di-push di atas keranjang sehingga tombol back pada rincian
  /// selalu kembali ke keranjang, lalu back dari keranjang tetap kembali ke
  /// halaman asal (Home atau Semua Menu) sesuai alur navigasi sebelumnya.
  Future<void> _bukaRincian(ItemKeranjang item) async {
    final produk = Produk(
      id: item.produkId,
      nama: item.nama,
      harga: item.hargaSatuan,
      kategori: 'Makanan',
      stok: 1,
      tersedia: true,
      varian: item.varian == null ? const [] : [item.varian!],
    );

    final hasil = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => HalamanRincianProduk(produk: produk),
      ),
    );

    // Bila pengguna menambah item dari halaman rincian, segarkan isi
    // keranjang agar jumlah dan subtotal terbaru dari server langsung tampil.
    if (hasil == true && mounted) {
      await _muatKeranjang(tampilkanMemuat: false);
    }
  }

  void _menujuCheckout() {
    // Checkout memuat ulang `GET /keranjang?kurir_id=` sendiri dari server
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (context) => const HalamanCheckout()));
  }

  @override
  Widget build(BuildContext context) {
    final keranjang = context.watch<PengelolaKeranjang>();

    return Scaffold(
      backgroundColor: TemaWarna.latarHalaman(context),
      appBar: AppBar(
        backgroundColor: TemaWarna.latarHalaman(context),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Teks(
          'Keranjang',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: TemaWarna.teksIsi(context),
          ),
        ),
        centerTitle: true,
      ),
      body: _bangunIsi(keranjang),
      bottomNavigationBar: keranjang.keadaan == KeadaanMuat.berhasil
          ? _bangunBilahBawahCheckout(keranjang)
          : null,
    );
  }

  Widget _bangunIsi(PengelolaKeranjang keranjang) {
    switch (keranjang.keadaan) {
      case KeadaanMuat.memuat:
        return const TampilanMuat(pesan: 'Memuat keranjang belanjamu...');

      case KeadaanMuat.galat:
        return TampilanGalat(
          galat: keranjang.galat,
          saatCobaLagi: _muatKeranjang,
        );

      case KeadaanMuat.kosong:
        // Keadaan kosong ramah + tombol kembali ke katalog (PRD 7.1)
        return TampilanKosong(
          ikon: Icons.shopping_bag_outlined,
          judul: 'Keranjang Belanja Kosong',
          pesan: 'Belum ada menu yang ditambahkan ke keranjang.',
          teksAksi: 'Pilih Menu Sekarang',
          saatAksiDitekan: () {
            if (widget.saatPilihMenu != null) {
              widget.saatPilihMenu!();
            } else if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
          },
        );

      case KeadaanMuat.berhasil:
        return RefreshIndicator(
          color: TemaWarna.cokelatUtama,
          onRefresh: () => _muatKeranjang(tampilkanMemuat: false),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              for (final item in keranjang.items)
                _kartuItemKeranjang(
                  item,
                  diproses: keranjang.sedangMemproses(item.id),
                ),
            ],
          ),
        );
    }
  }

  Widget _kartuItemKeranjang(ItemKeranjang item, {required bool diproses}) {
    final namaPorsi = item.varian?.nama ?? 'Reguler';
    final label = item.labelPedas;
    final catatan = item.catatan?.trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('kartu-keranjang-${item.id}'),
          onTap: diproses ? null : () => _bukaRincian(item),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 70,
                    height: 70,
                    child: GambarMenu(
                      produkId: item.produkId,
                      nama: item.nama,
                      kategori: item.kategori,
                      gambarUrl: item.gambarUrl,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Teks(
                        item.nama,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: TemaWarna.teksIsi(context),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Teks(
                        label == null
                            ? namaPorsi
                            : '${Bahasa.t(namaPorsi)} • ${Bahasa.t(label)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: TemaWarna.teksRedup(context),
                        ),
                      ),
                      if (catatan != null && catatan.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Teks(
                          'Catatan: $catatan',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                            color: TemaWarna.teksRedup(context),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Teks(
                        formatRupiah(item.hargaSatuan),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: TemaWarna.aksenHarga(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: Bahasa.t('Hapus item'),
                      icon: const Icon(Icons.delete_outline_rounded, size: 20),
                      color: Colors.grey.shade500,
                      onPressed: diproses ? null : () => _hapusItem(item),
                    ),
                    if (diproses)
                      const SizedBox(
                        width: 92,
                        height: 36,
                        child: Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: TemaWarna.cokelatUtama,
                            ),
                          ),
                        ),
                      )
                    else
                      PemilihJumlah(
                        nilai: item.jumlah,
                        tinggi: 36,
                        saatBerubah: (val) => _ubahJumlah(item, val),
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

  Widget _bangunBilahBawahCheckout(PengelolaKeranjang keranjang) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Teks(
                  'Subtotal',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: TemaWarna.teksIsi(context),
                  ),
                ),
                Teks(
                  // Subtotal dari `ringkasan.subtotal` server (D-06)
                  formatRupiah(keranjang.subtotal),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: TemaWarna.teksIsi(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TombolUtama(
              teks: 'Checkout',
              ikon: Icons.arrow_forward_rounded,
              warnaLatar: TemaWarna.cokelatUtama,
              onPressed: _menujuCheckout,
            ),
          ],
        ),
      ),
    );
  }
}
