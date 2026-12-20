import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../layanan/layanan_push.dart';
import '../pengelola/pengelola_notifikasi.dart';
import '../umum/tema_warna.dart';
import '../widget/navigasi_bawah.dart';
import 'halaman_katalog.dart';
import 'halaman_menu_favorit.dart';
import 'halaman_keranjang.dart';
import 'halaman_riwayat_pesanan.dart';
import 'halaman_akun.dart';

class HalamanUtama extends StatefulWidget {
  const HalamanUtama({super.key});

  @override
  State<HalamanUtama> createState() => _HalamanUtamaState();
}

class _HalamanUtamaState extends State<HalamanUtama>
    with WidgetsBindingObserver {
  int _indeks = 0;

  /// Jejak tab yang dikunjungi agar tombol back kembali ke tab sebelumnya,
  /// bukan langsung menutup aplikasi.
  final List<int> _jejakTab = <int>[];
  Timer? _timerNotifikasi;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_sinkronkanFavorit());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      LayananPush.prosesTertundaJikaSiap();
      unawaited(context.read<PengelolaNotifikasi>().segarkan());
    });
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
    if (muatSekarang && mounted) {
      unawaited(context.read<PengelolaNotifikasi>().segarkan());
    }
    _timerNotifikasi = Timer.periodic(
      const Duration(seconds: 8),
      (_) {
        if (!mounted) return;
        unawaited(context.read<PengelolaNotifikasi>().segarkan());
      },
    );
  }

  void _hentikanPolling() {
    _timerNotifikasi?.cancel();
    _timerNotifikasi = null;
  }

  Future<void> _sinkronkanFavorit() async {
    try {
      await FavoritLokal.sinkronkanDariServer();
    } catch (galat, jejak) {
      debugPrint('Sinkronisasi menu favorit gagal: $galat\n$jejak');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hentikanPolling();
    super.dispose();
  }

  void _pindahKeTab(int indeks) {
    if (indeks == _indeks) return;

    setState(() {
      if (_jejakTab.isEmpty || _jejakTab.last != _indeks) {
        _jejakTab.add(_indeks);
        if (_jejakTab.length > 10) _jejakTab.removeAt(0);
      }
      _indeks = indeks;
    });
  }

  /// Back: mundur satu tab. Di tab Home, back tetap menutup aplikasi.
  void _kembaliKeTabSebelumnya() {
    setState(() {
      _indeks = _jejakTab.isEmpty ? 0 : _jejakTab.removeLast();
    });
  }

  Future<void> _bukaKeranjang() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => HalamanKeranjang(
          saatPilihMenu: () {
            Navigator.of(context).pop();
            _pindahKeTab(0);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> halaman = [
      HalamanKatalog(
        saatBukaKeranjang: _bukaKeranjang,
        saatBukaAkun: () => _pindahKeTab(3),
      ),
      HalamanRiwayatPesanan(
        saatPilihMenu: () => _pindahKeTab(0),
        saatKembali: _kembaliKeTabSebelumnya,
      ),
      const HalamanMenuFavorit(),
      HalamanAkun(saatBukaRiwayat: () => _pindahKeTab(1)),
    ];

    return PopScope(
      // Hanya tab Home yang boleh menutup aplikasi; di tab lain tombol back
      // kembali ke tab sebelumnya.
      canPop: _indeks == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _kembaliKeTabSebelumnya();
      },
      child: Scaffold(
        backgroundColor: TemaWarna.latarHalaman(context),
        body: IndexedStack(
          index: _indeks,
          children: halaman,
        ),
        bottomNavigationBar: NavigasiBawah(
          indeks: _indeks,
          onTap: _pindahKeTab,
        ),
      ),
    );
  }
}
