import 'dart:async';

import 'package:flutter/material.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../umum/keadaan_muat.dart';
import '../umum/tema_warna.dart';
import '../widget/gambar_menu.dart';
import '../umum/bahasa.dart';

int? _idProduk(Map<String, dynamic> produk) {
  final nilai = produk['id'];

  if (nilai is int) {
    return nilai;
  }

  return int.tryParse(nilai?.toString() ?? '');
}

String _teks(dynamic nilai, [String cadangan = '']) {
  if (nilai == null) {
    return cadangan;
  }

  final hasil = nilai.toString().trim();

  return hasil.isEmpty ? cadangan : hasil;
}

int _angka(dynamic nilai) {
  if (nilai is int) {
    return nilai;
  }

  if (nilai is num) {
    return nilai.toInt();
  }

  return int.tryParse(nilai?.toString() ?? '') ?? 0;
}

String _formatRupiah(int nilai) {
  final teks = nilai.toString();
  final hasil = StringBuffer();

  for (var i = 0; i < teks.length; i++) {
    if (i > 0 && (teks.length - i) % 3 == 0) {
      hasil.write('.');
    }

    hasil.write(teks[i]);
  }

  return 'Rp $hasil';
}

Map<String, dynamic> _peta(dynamic nilai) {
  if (nilai is Map<String, dynamic>) {
    return nilai;
  }

  if (nilai is Map) {
    return Map<String, dynamic>.from(nilai);
  }

  return <String, dynamic>{};
}

class FavoritLokal {
  FavoritLokal._();

  static final Map<int, Map<String, dynamic>> _tersimpan =
      <int, Map<String, dynamic>>{};

  static final ValueNotifier<int> _versi = ValueNotifier<int>(0);

  static ValueNotifier<int> get versi => _versi;

  static List<Map<String, dynamic>> get semua =>
      _tersimpan.values.toList(growable: false);

  static bool berisi(int id) => _tersimpan.containsKey(id);

  static Future<void>? _sedangSinkron;
  static int _generasi = 0;
  static final Map<int, Object> _operasiBerjalan = <int, Object>{};

  static Future<void> sinkronkanDariServer({LayananApi? api}) {
    final sinkronisasiBerjalan = _sedangSinkron;
    if (sinkronisasiBerjalan != null) return sinkronisasiBerjalan;

    final generasi = _generasi;
    late final Future<void> proses;
    proses = (() async {
      try {
        final daftar = await (api ?? LayananApi()).ambilFavorit();
        if (generasi != _generasi) return;

        _tersimpan.clear();
        for (final item in daftar) {
          final id = _idProduk(item);
          if (id != null) {
            _tersimpan[id] = Map<String, dynamic>.from(item);
          }
        }
        _versi.value++;
      } finally {
        if (identical(_sedangSinkron, proses)) {
          _sedangSinkron = null;
        }
      }
    })();

    _sedangSinkron = proses;
    return proses;
  }

  static void bersihkan() {
    _generasi++;
    _tersimpan.clear();
    _operasiBerjalan.clear();
    _sedangSinkron = null;
    _versi.value++;
  }

  static Future<void> alihkan(
    Map<String, dynamic> produk, {
    LayananApi? api,
  }) async {
    final id = _idProduk(produk);
    if (id == null || _operasiBerjalan.containsKey(id)) return;

    final generasi = _generasi;
    final operasi = Object();
    _operasiBerjalan[id] = operasi;
    final sebelumnya = _tersimpan[id];
    final akanDihapus = sebelumnya != null;

    if (akanDihapus) {
      _tersimpan.remove(id);
    } else {
      _tersimpan[id] = Map<String, dynamic>.from(produk);
    }
    _versi.value++;

    try {
      if (akanDihapus) {
        await (api ?? LayananApi()).hapusFavorit(id);
      } else {
        await (api ?? LayananApi()).tambahFavorit(id);
      }
    } catch (_) {
      if (generasi == _generasi) {
        if (akanDihapus) {
          _tersimpan[id] = sebelumnya;
        } else {
          _tersimpan.remove(id);
        }
        _versi.value++;
      }
      rethrow;
    } finally {
      if (identical(_operasiBerjalan[id], operasi)) {
        _operasiBerjalan.remove(id);
      }
    }
  }

  static Future<void> hapus(int id, {LayananApi? api}) async {
    if (_operasiBerjalan.containsKey(id)) return;

    final generasi = _generasi;
    final operasi = Object();
    _operasiBerjalan[id] = operasi;
    final sebelumnya = _tersimpan.remove(id);
    _versi.value++;

    try {
      await (api ?? LayananApi()).hapusFavorit(id);
    } catch (_) {
      if (generasi == _generasi && sebelumnya != null) {
        _tersimpan[id] = sebelumnya;
        _versi.value++;
      }
      rethrow;
    } finally {
      if (identical(_operasiBerjalan[id], operasi)) {
        _operasiBerjalan.remove(id);
      }
    }
  }
}

class HalamanMenuFavorit extends StatefulWidget {
  const HalamanMenuFavorit({super.key});

  @override
  State<HalamanMenuFavorit> createState() => _HalamanMenuFavoritState();
}

class _HalamanMenuFavoritState extends State<HalamanMenuFavorit> {
  @override
  void initState() {
    super.initState();
    unawaited(_sinkronkanFavorit());
  }

  Future<void> _sinkronkanFavorit() async {
    try {
      await FavoritLokal.sinkronkanDariServer();
    } catch (galat, jejak) {
      debugPrint('Sinkronisasi menu favorit gagal: $galat\n$jejak');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Teks(
            'Favorit tidak dapat disinkronkan. Periksa koneksi lalu coba lagi.',
          ),
        ),
      );
    }
  }

  Future<void> _bukaPemilih() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.9,
          child: _LembarPilihFavorit(
            saatBerubah: () {
              if (mounted) {
                setState(() {});
              }
            },
          ),
        );
      },
    );

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _hapusFavorit(int id) async {
    try {
      await FavoritLokal.hapus(id);
    } catch (galat, jejak) {
      debugPrint('Penghapusan menu favorit gagal: $galat\n$jejak');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Teks('Favorit tidak dapat dihapus. Silakan coba lagi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: FavoritLokal.versi,
      builder: (context, _, _) {
        final favorit = FavoritLokal.semua;

        return Scaffold(
          backgroundColor: TemaWarna.latarHalaman(context),
          appBar: AppBar(
            title: const Teks('Menu Favorit'),
            backgroundColor: TemaWarna.latarHalaman(context),
            foregroundColor: TemaWarna.teksJudul(context),
            surfaceTintColor: Colors.transparent,
          ),
          body: favorit.isEmpty
              ? _tampilanKosong()
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: favorit.length,
                  itemBuilder: (BuildContext context, int indeks) {
                    final produk = favorit[indeks];

                    return _KartuFavorit(
                      produk: produk,
                      saatDihapus: () {
                        final id = _idProduk(produk);

                        if (id != null) {
                          _hapusFavorit(id);
                        }
                      },
                    );
                  },
                ),
          floatingActionButton: favorit.isEmpty
              ? null
              : FloatingActionButton.extended(
                  onPressed: _bukaPemilih,
                  backgroundColor: TemaWarna.cokelatUtama,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add),
                  label: const Teks('Tambah Favorit'),
                ),
        );
      },
    );
  }

  Widget _tampilanKosong() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: TemaWarna.latarChip(context),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.favorite_border,
                size: 44,
                color: TemaWarna.aksenUtama(context),
              ),
            ),
            const SizedBox(height: 24),
            Teks(
              'Belum ada menu favorit',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: TemaWarna.teksJudul(context),
              ),
            ),
            const SizedBox(height: 8),
            Teks(
              'Tandai menu kesukaanmu supaya lebih mudah ditemukan lagi.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: TemaWarna.teksRedup(context),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _bukaPemilih,
              style: FilledButton.styleFrom(
                backgroundColor: TemaWarna.cokelatUtama,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              icon: const Icon(Icons.add),
              label: const Teks('Pilih Menu Favorit'),
            ),
          ],
        ),
      ),
    );
  }
}

class _KartuFavorit extends StatelessWidget {
  const _KartuFavorit({required this.produk, required this.saatDihapus});

  final Map<String, dynamic> produk;
  final VoidCallback saatDihapus;

  @override
  Widget build(BuildContext context) {
    final nama = _teks(produk['nama'], 'Produk');
    final kategori = _teks(produk['kategori'], 'Menu');
    final gambarUrl = produk['gambar_url']?.toString();
    final harga = _angka(produk['harga']);
    final stok = _angka(produk['stok']);
    final tersedia = produk['tersedia'] != false && stok > 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withAlpha(18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: 68,
              height: 68,
              child: GambarMenu(
                nama: nama,
                kategori: kategori,
                gambarUrl: gambarUrl,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Teks(
                  nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: TemaWarna.teksJudul(context),
                  ),
                ),
                const SizedBox(height: 4),
                Teks(
                  kategori,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: TemaWarna.teksRedup(context),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Teks(
                      _formatRupiah(harga),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: TemaWarna.aksenHarga(context),
                      ),
                    ),
                    if (!tersedia) ...<Widget>[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: TemaWarna.latarBadgeMerah(context),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Teks(
                          'Habis',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: TemaWarna.merahHabis,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: saatDihapus,
            tooltip: Bahasa.t('Hapus dari favorit'),
            icon: const Icon(Icons.favorite, color: Colors.red),
          ),
        ],
      ),
    );
  }
}

class _LembarPilihFavorit extends StatefulWidget {
  const _LembarPilihFavorit({required this.saatBerubah});

  final VoidCallback saatBerubah;

  @override
  State<_LembarPilihFavorit> createState() => _LembarPilihFavoritState();
}

class _LembarPilihFavoritState extends State<_LembarPilihFavorit> {
  final LayananApi _layanan = LayananApi();
  KeadaanMuat _keadaan = KeadaanMuat.memuat;
  List<Map<String, dynamic>> _produk = <Map<String, dynamic>>[];
  String _pesanGalat = '';

  @override
  void initState() {
    super.initState();
    _muatProduk();
  }

  Future<void> _muatProduk() async {
    setState(() {
      _keadaan = KeadaanMuat.memuat;
      _pesanGalat = '';
    });

    try {
      final data = await _layanan.ambil('/produk');
      final daftar = data is List
          ? data
                .map(_peta)
                .where((Map<String, dynamic> item) => item.isNotEmpty)
                .toList()
          : <Map<String, dynamic>>[];

      if (!mounted) {
        return;
      }

      setState(() {
        _produk = daftar;
        _keadaan = daftar.isEmpty ? KeadaanMuat.kosong : KeadaanMuat.berhasil;
      });
    } on GalatApi catch (galat) {
      if (!mounted) {
        return;
      }

      setState(() {
        _pesanGalat = galat.pesan;
        _keadaan = KeadaanMuat.galat;
      });
    }
  }

  Future<void> _alihkan(Map<String, dynamic> produk) async {
    try {
      await FavoritLokal.alihkan(produk);
      widget.saatBerubah();
    } catch (galat, jejak) {
      debugPrint('Pembaruan menu favorit gagal: $galat\n$jejak');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Teks('Favorit tidak dapat diperbarui. Silakan coba lagi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: TemaWarna.latarHalaman(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            const SizedBox(height: 12),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: TemaWarna.garisBatas(context),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Teks(
                      'Pilih Menu Favorit',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: TemaWarna.teksJudul(context),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: Bahasa.t('Tutup'),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(child: _isi()),
          ],
        ),
      ),
    );
  }

  Widget _isi() {
    switch (_keadaan) {
      case KeadaanMuat.memuat:
        return const Center(child: CircularProgressIndicator());
      case KeadaanMuat.galat:
        return _tampilanGalat();
      case KeadaanMuat.kosong:
        return _tampilanKosong();
      case KeadaanMuat.berhasil:
        return _daftar();
    }
  }

  Widget _tampilanGalat() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.cloud_off, size: 44, color: TemaWarna.aksenUtama(context)),
            const SizedBox(height: 12),
            Teks(
              _pesanGalat.isEmpty ? 'Menu belum bisa dimuat.' : _pesanGalat,
              textAlign: TextAlign.center,
              style: TextStyle(color: TemaWarna.teksJudul(context)),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _muatProduk,
              icon: const Icon(Icons.refresh),
              label: const Teks('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tampilanKosong() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.restaurant_menu,
              size: 44,
              color: TemaWarna.aksenUtama(context),
            ),
            const SizedBox(height: 12),
            Teks(
              'Belum ada produk yang bisa dipilih.',
              textAlign: TextAlign.center,
              style: TextStyle(color: TemaWarna.teksJudul(context)),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _muatProduk,
              icon: const Icon(Icons.refresh),
              label: const Teks('Muat ulang'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _daftar() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: _produk.length,
      itemBuilder: (BuildContext context, int indeks) {
        final produk = _produk[indeks];
        final id = _idProduk(produk);
        final dipilih = id != null && FavoritLokal.berisi(id);
        final nama = _teks(produk['nama'], 'Produk');
        final kategori = _teks(produk['kategori'], 'Menu');
        final harga = _angka(produk['harga']);
        final stok = _angka(produk['stok']);
        final tersedia = produk['tersedia'] != false && stok > 0;

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: TemaWarna.latarKartu(context),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              onTap: id == null ? null : () => unawaited(_alihkan(produk)),
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: TemaWarna.latarChip(context),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        kategori.toLowerCase().contains('minum')
                            ? Icons.local_drink_outlined
                            : Icons.restaurant_outlined,
                        color: TemaWarna.aksenUtama(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Teks(
                            nama,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: TemaWarna.teksJudul(context),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Teks(
                            '${_formatRupiah(harga)} • '
                            '${tersedia ? Bahasa.t('Tersedia') : Bahasa.t('Habis')}',
                            style: TextStyle(
                              fontSize: 12,
                              color: TemaWarna.teksRedup(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      dipilih ? Icons.favorite : Icons.favorite_border,
                      color: dipilih
                          ? Colors.red
                          : TemaWarna.teksRedup(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}