import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../konfigurasi/konfigurasi.dart';
import '../layanan/cache_lokal.dart';
import '../umum/tema_warna.dart';

/// Menampilkan gambar menu secara offline-first:
/// RAM [CacheLokal] -> disk permanen (`makanyuk_img_cache`) -> jaringan -> aset lokal.
class GambarMenu extends StatefulWidget {
  const GambarMenu({
    super.key,
    required this.nama,
    required this.kategori,
    this.produkId,
    this.gambarUrl,
    this.fit = BoxFit.cover,
  });

  final String nama;
  final String kategori;
  final int? produkId;
  final String? gambarUrl;
  final BoxFit fit;

  static const Map<String, String> _asetMenu = {
    'ayambakarmadu': 'Ayam Bakar Madu.jpg',
    'ayamgeprek': 'Ayam geprek.jpg',
    'ayampenyetsambalijo': 'ayam penyet sambel.jpg',
    'baksomalang': 'Bakso Malang.jpg',
    'escendol': 'Es Cendol.jpg',
    'esjeruk': 'Es jeruk.jpg',
    'esteh': 'Es Teh.jpg',
    'estehleci': 'es leci.jpg',
    'estehmanis': 'es_teh_manis.jpg',
    'jusalpukat': 'Jus alpukat.jpg',
    'kopisusugulaaren': 'Kopi Susu Gula Aren.jpg',
    'matchalatte': 'macha latte.jpg',
    'miegorengjawa': 'mie_goreng_jawa.jpg',
    'nasigorengspesial': 'Nasi Goreng Spesial.jpg',
    'nasigorengkampung': 'nasi goreng kampung.jpg',
    'nasipecel': 'Nasi Pecel.jpg',
    'pisanggorengcokelat': 'pisang goreng coklat.jpg',
    'pisanggorengcoklat': 'pisang goreng coklat.jpg',
    'rawondaging': 'Rawon Daging.jpg',
    'sateayammadura': 'sate ayam mdr.jpg',
    'sotoayamlamongan': 'Soto Lamongan.jpg',
    'sotolamongan': 'Soto Lamongan.jpg',
    'wedangjahe': 'Wedang Jahe.jpg',
  };

  @override
  State<GambarMenu> createState() => _GambarMenuState();
}

class _GambarMenuState extends State<GambarMenu> {
  String? _urlEfektif;
  Uint8List? _bytesGambar;
  int _tokenMuat = 0;

  @override
  void initState() {
    super.initState();
    _siapkanGambar();
  }

  @override
  void didUpdateWidget(covariant GambarMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gambarUrl != widget.gambarUrl ||
        oldWidget.nama != widget.nama ||
        oldWidget.produkId != widget.produkId) {
      _siapkanGambar();
    }
  }

  String? _selesaikanUrl() {
    final langsung = Konfigurasi.normalisasiUrlGambar(widget.gambarUrl);
    if (langsung != null && langsung.isNotEmpty) return langsung;
    return CacheLokal.cariInfoProduk(
      produkId: widget.produkId,
      nama: widget.nama,
    )?.gambarUrl;
  }

  void _siapkanGambar() {
    final url = _selesaikanUrl();
    _urlEfektif = url;

    if (url == null || url.isEmpty) {
      _tokenMuat++;
      _bytesGambar = null;
      return;
    }

    final dariMemori = CacheLokal.ambilGambarMemori(url);
    if (dariMemori != null) {
      _tokenMuat++;
      _bytesGambar = dariMemori;
      return;
    }

    _bytesGambar = null;
    final token = ++_tokenMuat;
    unawaited(_muatDariDiskAtauJaringan(url, token));
  }

  Future<void> _muatDariDiskAtauJaringan(String url, int token) async {
    final bytes = await CacheLokal.muatAtauUnduhGambar(url);
    if (!mounted || token != _tokenMuat) return;
    if (bytes != null && bytes.isNotEmpty) {
      setState(() => _bytesGambar = bytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final namaNormal = CacheLokal.normalisasiNamaProduk(widget.nama);
    final namaAset = GambarMenu._asetMenu[namaNormal];
    final infoCache = CacheLokal.cariInfoProduk(
      produkId: widget.produkId,
      nama: widget.nama,
    );
    final kategoriEfektif =
        (widget.kategori.trim().isNotEmpty &&
            !(widget.kategori == 'Makanan' &&
                infoCache != null &&
                infoCache.kategori != 'Makanan'))
        ? widget.kategori
        : (infoCache?.kategori ?? widget.kategori);
    final ikon = kategoriEfektif.toLowerCase().contains('minum')
        ? Icons.local_cafe_rounded
        : (kategoriEfektif.toLowerCase().contains('snack')
              ? Icons.cookie_rounded
              : Icons.restaurant_rounded);

    Widget cadanganLokal() {
      return namaAset == null
          ? _ikonCadangan(ikon)
          : Image.asset(
              'assets/images/menu/$namaAset',
              fit: widget.fit,
              errorBuilder: (context, error, stackTrace) => _ikonCadangan(ikon),
            );
    }

    final bytes = _bytesGambar;
    final url = _urlEfektif;

    Widget isi;
    if (bytes != null && bytes.isNotEmpty) {
      isi = Image.memory(
        bytes,
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => cadanganLokal(),
      );
    } else if (url != null && url.isNotEmpty) {
      isi = Image.network(
        url,
        fit: widget.fit,
        errorBuilder: (context, error, stackTrace) => cadanganLokal(),
      );
    } else {
      isi = cadanganLokal();
    }

    return ColoredBox(color: TemaWarna.latarChip(context), child: isi);
  }

  Widget _ikonCadangan(IconData ikon) {
    return Center(child: Icon(ikon, size: 38, color: TemaWarna.cokelatMuda));
  }
}
