import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../layanan/sesi_auth.dart';
import '../model/info_toko.dart';
import '../model/produk.dart';
import '../pengelola/pengelola_auth.dart';
import '../pengelola/pengelola_keranjang.dart';
import '../pengelola/pengelola_notifikasi.dart';
import '../umum/keadaan_muat.dart';
import '../umum/tema_warna.dart';
import '../umum/format_rupiah.dart';
import '../umum/galat_ui.dart';
import '../widget/bilah_pencarian.dart';
import '../widget/gambar_menu.dart';
import '../widget/kartu_produk.dart';
import '../widget/tampilan_galat.dart';
import '../widget/tampilan_kosong.dart';
import '../widget/tampilan_muat.dart';
import 'halaman_keranjang.dart';
import 'halaman_menu_favorit.dart';
import 'halaman_notifikasi.dart';
import 'halaman_rincian_produk.dart';
import 'halaman_semua_menu.dart';
import '../umum/bahasa.dart';

/// Halaman Home / Katalog Produk (Kelompok 1: Makanan & Minuman).
///
/// Struktur tampilan mengikuti `home.png` dengan bagian atas personal:
/// top bar, sapaan besar, search bar pill, banner promo, empat kategori bulat,
/// lalu daftar "Menu Terlaris".
///
/// Aturan stok: hanya produk `dapatDipesan` (tersedia **dan** `stok > 0`)
/// yang dirender. Menu habis disembunyikan sepenuhnya karena visibilitasnya
/// diatur dari panel admin.
class HalamanKatalog extends StatefulWidget {
  /// Membuka keranjang dari tab utama. Mengembalikan `Future` agar Home
  /// bisa menyegarkan lencana `jumlah_item` setelah halaman keranjang ditutup.
  final Future<void> Function()? saatBukaKeranjang;

  /// Membuka tab Profil saat avatar di top bar diketuk.
  final VoidCallback? saatBukaAkun;

  const HalamanKatalog({super.key, this.saatBukaKeranjang, this.saatBukaAkun});

  @override
  State<HalamanKatalog> createState() => _HalamanKatalogState();
}

class _HalamanKatalogState extends State<HalamanKatalog>
    with WidgetsBindingObserver {
  static const List<({String nama, IconData ikon})> _kategoriHome = [
    (nama: 'Semua', ikon: Icons.local_cafe_outlined),
    (nama: 'Minuman', ikon: Icons.local_drink_outlined),
    (nama: 'Makanan', ikon: Icons.restaurant_outlined),
    (nama: 'Snack', ikon: Icons.cookie_outlined),
  ];

  final LayananApi _layanan = LayananApi();

  // Pengelolaan 4 Keadaan Layar Eksplisit
  KeadaanMuat _keadaan = KeadaanMuat.memuat;

  List<Produk> _daftarProduk = [];
  GalatApi? _galat;

  String _kataKunciCari = '';
  Timer? _debounceCari;
  final PageController _bannerSpesialController = PageController();
  int _indeksBannerSpesial = 0;

  // Data ringkas pengguna untuk top bar personal
  String _namaPengguna = 'Pelanggan';

  // Status operasional toko dari panel Admin (`GET /api/toko`).
  InfoToko? _infoToko;
  Timer? _timerStatusToko;
  bool _sedangMemuatStatusToko = false;

  /// Floating bar keranjang hanya tampil sementara setelah item ditambahkan,
  /// lalu hilang otomatis setelah 7 detik.
  bool _tampilkanBarKeranjang = false;
  Timer? _timerBarKeranjang;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _muatDataProduk();
    _muatProfilRingkas();
    _mulaiPemantauanStatusToko();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _muatStatusKeranjang();
      context.read<PengelolaNotifikasi>().segarkan();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timerStatusToko?.cancel();
    _debounceCari?.cancel();
    _timerBarKeranjang?.cancel();
    _bannerSpesialController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _mulaiPemantauanStatusToko();
      unawaited(_muatDataProduk(tampilkanMemuat: false));
    } else {
      _timerStatusToko?.cancel();
      _timerStatusToko = null;
    }
  }

  /// Memantau buka/tutup toko dan perubahan katalog admin secara berkala.
  void _mulaiPemantauanStatusToko() {
    _timerStatusToko?.cancel();
    unawaited(_muatStatusToko());
    _timerStatusToko = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      unawaited(_muatStatusToko());
      unawaited(_muatDataProduk(tampilkanMemuat: false));
    });
  }

  Future<void> _muatStatusToko() async {
    if (_sedangMemuatStatusToko) return;
    _sedangMemuatStatusToko = true;

    try {
      final info = await _layanan.ambilInfoToko();
      if (!mounted) return;

      final lama = _infoToko;
      if (lama == null ||
          lama.buka != info.buka ||
          lama.tutupManual != info.tutupManual ||
          lama.jamBuka != info.jamBuka ||
          lama.jamTutup != info.jamTutup ||
          lama.pesan != info.pesan) {
        setState(() => _infoToko = info);
      }
    } catch (_) {
      // Pertahankan status terakhir agar lencana tidak berkedip saat offline.
    } finally {
      _sedangMemuatStatusToko = false;
    }
  }

  /// Menampilkan floating cart bar sementara (3 detik) dan bisa ditutup manual.
  void _tampilkanBarKeranjangSementara() {
    _timerBarKeranjang?.cancel();
    if (!mounted) return;

    setState(() => _tampilkanBarKeranjang = true);
    _timerBarKeranjang = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() => _tampilkanBarKeranjang = false);
    });
  }

  void _sembunyikanBarKeranjang() {
    _timerBarKeranjang?.cancel();
    if (!mounted || !_tampilkanBarKeranjang) return;
    setState(() => _tampilkanBarKeranjang = false);
  }

  /// Nama yang tampil di top bar: nama akun dari Provider auth, lalu nama
  /// penerima pesanan terakhir, dan terakhir sapaan default.
  String _namaTampilanDari(PengelolaAuth auth) {
    final namaSesi =
        auth.pengguna?.nama.trim() ?? SesiAuth.pengguna?.nama.trim() ?? '';
    if (namaSesi.isNotEmpty) return namaSesi;

    final namaLokal = _namaPengguna.trim();
    return namaLokal.isEmpty ? 'Pelanggan' : namaLokal;
  }

  /// Mengambil nama penerima dari pesanan terakhir sebagai cadangan bila
  /// nama akun belum tersedia di sesi.
  Future<void> _muatProfilRingkas() async {
    try {
      final pesanan = await _layanan.ambilDaftarPesanan();
      if (!mounted) return;
      final nama = pesanan.isEmpty ? '' : pesanan.first.namaPenerima.trim();
      if (nama.isEmpty) return;

      setState(() => _namaPengguna = nama);
    } catch (_) {
      // Top bar tetap memakai nama akun atau sapaan default.
    }
  }

  /// Mengambil jumlah notifikasi belum dibaca untuk lencana lonceng.
  Future<void> _bukaNotifikasi() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (context) => const HalamanNotifikasi()));
  }

  /// Seluruh produk dari server (menu stok habis tetap tampil ala Gojek/Grab).
  /// Produk tersedia diutamakan di atas, diikuti favorit, lalu menu terbaru.
  List<Produk> get _produkTersedia {
    final hasil = List<Produk>.of(_daftarProduk);
    hasil.sort((a, b) {
      final aSiap = a.dapatDipesan ? 1 : 0;
      final bSiap = b.dapatDipesan ? 1 : 0;
      final urutanStok = bSiap.compareTo(aSiap);
      if (urutanStok != 0) return urutanStok;

      final aFavorit = FavoritLokal.berisi(a.id) ? 1 : 0;
      final bFavorit = FavoritLokal.berisi(b.id) ? 1 : 0;
      final urutanFavorit = bFavorit.compareTo(aFavorit);
      if (urutanFavorit != 0) return urutanFavorit;
      return b.id.compareTo(a.id);
    });
    return hasil;
  }

  /// Saat mencari, tampilkan seluruh hasil; selain itu tampilkan hingga 6 menu
  /// agar produk tersedia dan menu habis terwakili dengan rapi.
  List<Produk> get _daftarProdukTampil {
    final daftar = _produkTersedia;
    if (_kataKunciCari.trim().isNotEmpty) return daftar;
    return daftar.take(6).toList(growable: false);
  }

  /// Menu penawaran spesial yang ditambahkan admin, terbaru di paling depan.
  List<Produk> get _produkPenawaranSpesial {
    final daftar = _produkTersedia
        .where((p) => p.penawaranSpesial && p.dapatDipesan)
        .toList(growable: false);
    final hasil = List<Produk>.of(daftar);
    hasil.sort((a, b) => b.id.compareTo(a.id));
    return hasil;
  }

  /// `GET /api/produk?cari=` — pencarian dikerjakan server dan mendukung cache offline.
  Future<void> _muatDataProduk({bool tampilkanMemuat = true}) async {
    if (tampilkanMemuat) {
      setState(() {
        _keadaan = KeadaanMuat.memuat;
        _galat = null;
      });
    }

    try {
      final hasil = await _layanan.ambilDaftarProduk(
        cari: _kataKunciCari.trim().isEmpty ? null : _kataKunciCari.trim(),
      );

      if (!mounted) return;

      setState(() {
        _daftarProduk = hasil;
        // Keadaan kosong dipisahkan secara eksplisit dari galat.
        _keadaan = hasil.isEmpty ? KeadaanMuat.kosong : KeadaanMuat.berhasil;
      });
    } on GalatApi catch (galat) {
      if (!mounted || (!tampilkanMemuat && _daftarProduk.isNotEmpty)) return;
      setState(() {
        _galat = galat;
        _keadaan = KeadaanMuat.galat;
      });
    } catch (_) {
      if (!mounted || (!tampilkanMemuat && _daftarProduk.isNotEmpty)) return;
      setState(() {
        _galat = GalatApi.umum();
        _keadaan = KeadaanMuat.galat;
      });
    }
  }

  /// Menyegarkan status keranjang dari server melalui `PengelolaKeranjang`.
  Future<void> _muatStatusKeranjang() async {
    final keranjang = context.read<PengelolaKeranjang>();
    await keranjang.segarkan();
    if (!mounted) return;
    if (keranjang.jumlahItem <= 0) {
      _sembunyikanBarKeranjang();
    }
  }

  void _ubahKataKunci(String kataKunci) {
    _debounceCari?.cancel();
    // Debounce ±400 ms
    _debounceCari = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      setState(() {
        _kataKunciCari = kataKunci;
      });
      _muatDataProduk(tampilkanMemuat: false);
    });
  }

  Future<void> _bukaRincian(Produk produk) async {
    final hasil = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => HalamanRincianProduk(produk: produk),
      ),
    );

    if (hasil == true) {
      _muatStatusKeranjang();
      _tampilkanBarKeranjangSementara();
    }
    if (mounted) setState(() {});
  }

  Future<void> _tambahLangsung(Produk produk) async {
    if (!produk.dapatDipesan) return;

    try {
      await context.read<PengelolaKeranjang>().tambahItem(
        produkId: produk.id,
        jumlah: 1,
        varianId: produk.varianPorsi.isNotEmpty
            ? produk.idVarian(produk.varianPorsi.first)
            : null,
        tingkatPedas: produk.bisaPedas ? 'tidak_pedas' : null,
      );

      _tampilkanBarKeranjangSementara();

      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            dismissDirection: DismissDirection.horizontal,
            duration: const Duration(milliseconds: 1500),
            showCloseIcon: true,
            closeIconColor: Colors.white,
            backgroundColor: TemaWarna.cokelatPekat,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            content: Teks('${produk.nama} ditambahkan ke keranjang'),
          ),
        );
    } on GalatApi catch (galat) {
      if (!mounted) return;
      tampilkanGalat(context, galat);
    }
  }

  Future<void> _navigasiKeKeranjang() async {
    _sembunyikanBarKeranjang();
    if (widget.saatBukaKeranjang != null) {
      await widget.saatBukaKeranjang!();
    } else {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (context) => const HalamanKeranjang()));
    }

    if (mounted) await _muatStatusKeranjang();
  }

  /// Membuka halaman Semua Menu dengan tab kategori yang langsung terpilih.
  Future<void> _bukaSemuaMenu({String kategori = 'Semua'}) async {
    final keranjang = context.read<PengelolaKeranjang>();
    final jumlahSebelum = keranjang.jumlahItem;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => HalamanSemuaMenu(
          kategoriAwal: kategori,
          saatBukaKeranjang: widget.saatBukaKeranjang,
        ),
      ),
    );

    if (!mounted) return;
    await _muatStatusKeranjang();
    if (!mounted) return;
    if (keranjang.jumlahItem > jumlahSebelum) {
      _tampilkanBarKeranjangSementara();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final totalItemKeranjang = context.watch<PengelolaKeranjang>().jumlahItem;

    return Scaffold(
      backgroundColor: TemaWarna.latarHalaman(context),
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: TemaWarna.cokelatKaramel,
              onRefresh: () async {
                await Future.wait([
                  _muatDataProduk(tampilkanMemuat: false),
                  _muatStatusKeranjang(),
                  _muatProfilRingkas(),
                  _muatStatusToko(),
                  context.read<PengelolaNotifikasi>().segarkan(),
                ]);
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _bangunHeaderAtas()),
                  SliverToBoxAdapter(child: _bangunKategori()),
                  SliverToBoxAdapter(child: _bangunJudulSeksi()),
                  _bangunAreaKonten(),
                  SliverToBoxAdapter(
                    child: SizedBox(height: totalItemKeranjang > 0 ? 120 : 28),
                  ),
                ],
              ),
            ),
          ),

          // Floating cart bar tampil sementara setelah item ditambahkan.
          if (totalItemKeranjang > 0 && _tampilkanBarKeranjang)
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: _bangunFloatingCartBar(),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // Bagian atas Home: top bar, sapaan, pencarian, banner promo
  // ---------------------------------------------------------------
  Widget _bangunHeaderAtas() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _bangunTopBar(),
          const SizedBox(height: 22),
          _bangunSapaan(),
          const SizedBox(height: 18),
          _bangunPencarian(),
          const SizedBox(height: 16),
          _bangunBannerPromo(),
          const SizedBox(height: 18),
        ],
      ),
    );
  }

  Widget _bangunTopBar() {
    final auth = context.watch<PengelolaAuth>();
    final namaTampilan = _namaTampilanDari(auth);

    return Row(
      children: [
        _bangunAvatarPengguna(auth, namaTampilan),
        const SizedBox(width: 10),
        // Identitas pengguna dengan status buka/tutup toko di sisi kanan.
        Expanded(
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: TemaWarna.latarKartu(context),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: TemaWarna.garisBatas(context)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Teks(
                    namaTampilan,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: TemaWarna.teksIsi(context),
                    ),
                  ),
                ),
                if (_infoToko != null) ...[
                  const SizedBox(width: 10),
                  Container(
                    width: 1,
                    height: 14,
                    color: TemaWarna.garisBatas(context),
                  ),
                  const SizedBox(width: 10),
                  _bangunStatusToko(_infoToko!),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        _bangunTombolNotifikasi(),
        const SizedBox(width: 8),
        _bangunTombolKeranjang(),
      ],
    );
  }

  Widget _bangunStatusToko(InfoToko info) {
    final gelap = TemaWarna.isGelap(context);
    final warna = info.buka
        ? (gelap ? const Color(0xFF81C784) : TemaWarna.hijauBuka)
        : (gelap ? const Color(0xFFEF9A9A) : TemaWarna.merahHabis);

    return Semantics(
      label: '${Bahasa.t('Status Toko')}: ${Bahasa.t(info.labelStatus)}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: warna, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Teks(
            Bahasa.statusToko(info.buka),
            style: TextStyle(
              fontSize: 11.5,
              height: 1,
              fontWeight: FontWeight.w600,
              color: warna,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bangunAvatarPengguna(PengelolaAuth auth, String nama) {
    final inisial = nama.characters.first.toUpperCase();
    final avatar = auth.pengguna?.avatar ?? SesiAuth.pengguna?.avatar;

    return GestureDetector(
      onTap: widget.saatBukaAkun,
      child: CircleAvatar(
        radius: 22,
        backgroundColor: TemaWarna.latarAksenLembut(context),
        backgroundImage: avatar?.isNotEmpty == true
            ? NetworkImage(avatar!)
            : null,
        child: avatar?.isNotEmpty == true
            ? null
            : Teks(
                inisial,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: TemaWarna.teksJudul(context),
                ),
              ),
      ),
    );
  }

  /// Tombol lonceng dengan lencana jumlah notifikasi belum dibaca.
  Widget _bangunTombolNotifikasi() {
    final jumlahNotifikasi = context
        .watch<PengelolaNotifikasi>()
        .jumlahBelumDibaca;

    return Material(
      color: TemaWarna.latarKartu(context),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: _bukaNotifikasi,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: TemaWarna.garisBatas(context)),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.notifications_none_rounded,
                size: 22,
                color: TemaWarna.teksJudul(context),
              ),
              if (jumlahNotifikasi > 0)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    constraints: const BoxConstraints(minWidth: 15),
                    decoration: BoxDecoration(
                      color: TemaWarna.merahHabis,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                    child: Teks(
                      jumlahNotifikasi > 9 ? '9+' : '$jumlahNotifikasi',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tombol keranjang bulat berbingkai tipis dengan titik indikator.
  Widget _bangunTombolKeranjang() {
    final totalItemKeranjang = context.watch<PengelolaKeranjang>().jumlahItem;

    return Material(
      color: TemaWarna.latarKartu(context),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: _navigasiKeKeranjang,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: TemaWarna.garisBatas(context)),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.shopping_bag_outlined,
                size: 22,
                color: TemaWarna.teksJudul(context),
              ),
              if (totalItemKeranjang > 0)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: TemaWarna.cokelatKaramel,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bangunSapaan() {
    const gaya = TextStyle(
      fontSize: 31,
      height: 1.08,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Teks(
          'Klik, Pesan, Masuk,',
          style: gaya.copyWith(color: TemaWarna.teksIsi(context)),
        ),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: Bahasa.t('Saatnya '),
                style: gaya.copyWith(color: TemaWarna.teksIsi(context)),
              ),
              TextSpan(
                text: Bahasa.t('Makan Yuk!'),
                style: gaya.copyWith(color: TemaWarna.aksenHarga(context)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bangunPencarian() {
    return BilahPencarian(
      nilaiAwal: _kataKunciCari,
      saatCari: _ubahKataKunci,
      saatFilterDitekan: () => _bukaSemuaMenu(),
      petunjuk: 'Cari menu favoritmu...',
      radius: 30,
      filterDiDalam: true,
      ikonFilter: Icons.tune,
    );
  }

  Widget _bangunBannerPromo() {
    final daftarSpesial = _produkPenawaranSpesial;
    if (daftarSpesial.isEmpty) {
      return _bangunKartuBannerPromo(
        judulUtama: 'DISKON 40%',
        subteks: 'Untuk pesanan pertamamu',
        onPesan: () => _bukaSemuaMenu(),
      );
    }

    if (daftarSpesial.length == 1) {
      return _bangunKartuProdukSpesial(daftarSpesial.first);
    }

    final indeksAktif = _indeksBannerSpesial.clamp(0, daftarSpesial.length - 1);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 172,
          child: PageView.builder(
            controller: _bannerSpesialController,
            itemCount: daftarSpesial.length,
            onPageChanged: (indeks) {
              setState(() => _indeksBannerSpesial = indeks);
            },
            itemBuilder: (context, indeks) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: _bangunKartuProdukSpesial(daftarSpesial[indeks]),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < daftarSpesial.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == indeksAktif ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: i == indeksAktif
                      ? TemaWarna.aksenHarga(context)
                      : TemaWarna.teksRedup(context).withAlpha(90),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _bangunKartuProdukSpesial(Produk produk) {
    final label = produk.labelPenawaran?.trim();
    final judulUtama = (label != null && label.isNotEmpty)
        ? label
        : (produk.diskonPersen != null && produk.diskonPersen! > 0
              ? 'DISKON ${produk.diskonPersen}%'
              : produk.nama);

    final teksTambahan = produk.teksPenawaran?.trim();
    final subteks = (teksTambahan != null && teksTambahan.isNotEmpty)
        ? '${produk.nama} • ${formatRupiah(produk.harga)}\n$teksTambahan'
        : '${produk.nama} • ${formatRupiah(produk.harga)}';

    return _bangunKartuBannerPromo(
      judulUtama: judulUtama,
      subteks: subteks,
      onPesan: () => _bukaRincian(produk),
      produk: produk,
    );
  }

  Widget _bangunKartuBannerPromo({
    required String judulUtama,
    required String subteks,
    required VoidCallback onPesan,
    Produk? produk,
  }) {
    final gelap = TemaWarna.isGelap(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: gelap
              ? const [Color(0xFF3E281C), Color(0xFF533320)]
              : const [Color(0xFFFBE9D7), Color(0xFFF4D3B3)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x145D3A1A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Teks(
                  'PENAWARAN SPESIAL',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: TemaWarna.aksenHarga(context),
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Teks(
                    judulUtama,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 24,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: TemaWarna.teksJudul(context),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Teks(
                  subteks,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: gelap
                        ? TemaWarna.gelapTeksSekunder
                        : const Color(0xFF7A5A40),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: onPesan,
                  style: FilledButton.styleFrom(
                    backgroundColor: TemaWarna.cokelatPekat,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Teks('Pesan Sekarang'),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 124,
                width: double.infinity,
                child: produk != null
                    ? GambarMenu(
                        nama: produk.nama,
                        kategori: produk.kategori,
                        gambarUrl: produk.gambarUrl,
                      )
                    : Image.asset(
                        'assets/images/menu/Nasi Goreng Spesial.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          color: const Color(0xFFF3D9C0),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.restaurant_rounded,
                            size: 40,
                            color: TemaWarna.cokelatKaramel,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // Bagian bawah Home: kategori bulat & judul section
  // ---------------------------------------------------------------
  Widget _bangunKategori() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      child: Row(
        children: [
          for (final kategori in _kategoriHome)
            Expanded(
              child: InkWell(
                onTap: () => _bukaSemuaMenu(kategori: kategori.nama),
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: TemaWarna.latarAksenLembut(context),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          kategori.ikon,
                          size: 22,
                          color: TemaWarna.teksJudul(context),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Teks(
                        kategori.nama,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: TemaWarna.teksIsi(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bangunJudulSeksi() {
    final sedangMencari = _kataKunciCari.trim().isNotEmpty;
    final judul = sedangMencari
        ? 'Hasil Pencarian "$_kataKunciCari"'
        : 'Menu Terlaris';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
      child: Row(
        children: [
          Expanded(
            child: Teks(
              judul,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                color: TemaWarna.teksIsi(context),
              ),
            ),
          ),
          TextButton(
            onPressed: () => _bukaSemuaMenu(),
            style: TextButton.styleFrom(
              foregroundColor: TemaWarna.teksJudul(context),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Teks(
                  'Lihat Semua',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: TemaWarna.aksenHarga(context),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: TemaWarna.aksenHarga(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Menampilkan widget sesuai keadaan layar.
  Widget _bangunAreaKonten() {
    switch (_keadaan) {
      case KeadaanMuat.memuat:
        return const SliverFillRemaining(
          hasScrollBody: false,
          child: TampilanMuat(pesan: 'Menyiapkan menu terlaris...'),
        );

      case KeadaanMuat.galat:
        return SliverFillRemaining(
          hasScrollBody: false,
          child: TampilanGalat(galat: _galat, saatCobaLagi: _muatDataProduk),
        );

      case KeadaanMuat.kosong:
        return SliverFillRemaining(
          hasScrollBody: false,
          child: TampilanKosong(
            judul: 'Menu Tidak Ditemukan',
            pesan: _kataKunciCari.trim().isNotEmpty
                ? 'Tidak ada menu tersedia dengan nama "$_kataKunciCari". Coba kata kunci lain.'
                : 'Belum ada menu yang tersedia saat ini. Silakan cek kembali nanti.',
            teksAksi: _kataKunciCari.trim().isNotEmpty
                ? 'Reset Pencarian'
                : 'Muat Ulang',
            saatAksiDitekan: () {
              _debounceCari?.cancel();
              setState(() {
                _kataKunciCari = '';
              });
              _muatDataProduk();
            },
          ),
        );

      case KeadaanMuat.berhasil:
        final daftar = _daftarProdukTampil;
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              mainAxisExtent: 236,
            ),
            delegate: SliverChildBuilderDelegate((context, index) {
              final produk = daftar[index];
              return KartuProduk(
                produk: produk,
                onTap: () => _bukaRincian(produk),
                onTambah: () => _tambahLangsung(produk),
              );
            }, childCount: daftar.length),
          ),
        );
    }
  }

  /// Floating Cart Bar sesuai rancangan UI MakanYuk! (dapat digeser/tutup).
  Widget _bangunFloatingCartBar() {
    final keranjang = context.watch<PengelolaKeranjang>();

    return Dismissible(
      key: const ValueKey('floating_cart_bar'),
      direction: DismissDirection.horizontal,
      onDismissed: (_) => _sembunyikanBarKeranjang(),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: BoxDecoration(
          color: TemaWarna.cokelatPekat,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(45),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: TemaWarna.cokelatKaramel,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.shopping_bag_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Teks(
                    '${keranjang.jumlahItem} item di keranjang',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Teks(
                    formatRupiah(keranjang.subtotal),
                    style: TextStyle(
                      color: Colors.white.withAlpha(210),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: _navigasiKeKeranjang,
              style: FilledButton.styleFrom(
                backgroundColor: TemaWarna.cokelatKaramel,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded, size: 16),
              label: const Teks(
                'Checkout',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              tooltip: Bahasa.t('Tutup'),
              onPressed: _sembunyikanBarKeranjang,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.only(left: 4),
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              icon: const Icon(
                Icons.close_rounded,
                color: Colors.white70,
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
