import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../model/metode_pembayaran.dart';
import '../umum/bahasa.dart';

/// Popup "Pilih Pembayaran" bergaya katalog kanal pembayaran.
///
/// Konsep mengikuti referensi: lembar gelap dengan kartu QRIS unggulan,
/// pita "BEST PRICE", lalu bagian E-Wallet, Virtual Account, dan
/// Convenience Store yang bisa dibuka-tutup.
Future<String?> tampilkanPopupMetodePembayaran({
  required BuildContext context,
  required List<MetodePembayaran> daftarMetode,
  required String? kodeTerpilih,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.62),
    builder: (context) => _PopupMetodePembayaran(
      daftarMetode: daftarMetode,
      kodeTerpilih: kodeTerpilih,
    ),
  );
}

/// Label merek ringkas untuk kode metode Xendit, mis. `xendit_gopay` → GoPay.
String labelMetodePembayaran(MetodePembayaran metode) {
  final kode = metode.kode.toLowerCase();

  if (kode.contains('qris')) return 'QRIS';
  if (kode.contains('gopay')) return 'GoPay';
  if (kode.contains('dana')) return 'DANA';
  if (kode.contains('ovo')) return 'OVO';
  if (kode.contains('shopeepay')) return 'ShopeePay';
  if (kode.contains('linkaja')) return 'LinkAja';
  if (kode.contains('alfamart')) return 'Alfamart';
  if (kode.contains('indomaret')) return 'Indomaret';
  if (kode.contains('transfer') || kode.contains('va')) {
    return 'Transfer Bank';
  }

  return metode.nama.isEmpty ? metode.kode : metode.nama;
}

/// Warna merek untuk logo dan aksen kartu metode pembayaran.
Color warnaMetodePembayaran(MetodePembayaran metode) {
  final kode = metode.kode.toLowerCase();

  if (kode.contains('qris')) return const Color(0xFFE31E24);
  if (kode.contains('gopay')) return const Color(0xFF00AED6);
  if (kode.contains('dana')) return const Color(0xFF118EEA);
  if (kode.contains('ovo')) return const Color(0xFF4C3494);
  if (kode.contains('shopeepay')) return const Color(0xFFEE4D2D);
  if (kode.contains('linkaja')) return const Color(0xFFE21F26);
  if (kode.contains('alfamart')) return const Color(0xFFE31E24);
  if (kode.contains('indomaret')) return const Color(0xFFF7A600);
  if (kode.contains('transfer') || kode.contains('va')) {
    return const Color(0xFF1A6BB5);
  }

  return _cokelatKaramel;
}

/// Ikon pendukung untuk kartu metode pembayaran terpilih di checkout.
IconData ikonMetodePembayaran(MetodePembayaran metode) {
  return switch (_kategoriDari(metode)) {
    _Kategori.qris => Icons.qr_code_2_rounded,
    _Kategori.virtualAccount => Icons.account_balance_rounded,
    _Kategori.gerai => Icons.storefront_rounded,
    _ => Icons.account_balance_wallet_rounded,
  };
}

/// Keterangan singkat yang ditampilkan di kartu metode terpilih.
String keteranganMetodePembayaran(MetodePembayaran metode) {
  return switch (_kategoriDari(metode)) {
    _Kategori.qris => 'Scan sekali, bayar dari aplikasi apa pun',
    _Kategori.ewallet => 'Saldo e-wallet dipotong otomatis',
    _Kategori.virtualAccount => 'Nomor virtual account dari bank pilihanmu',
    _Kategori.gerai => 'Bayar tunai di gerai terdekat',
    _Kategori.lainnya => 'Pembayaran aman melalui Xendit',
  };
}

// Palet lembar gelap hangat agar kartu kanal dan pita "BEST PRICE" menonjol,
// tetap selaras dengan warna cokelat MakanYuk!.
const Color _latarLembar = Color(0xFF211A16);
const Color _latarKartu = Color(0xFF3A2F28);
const Color _latarBagian = Color(0xFF2B221D);
const Color _garisLembut = Color(0xFF493B32);
const Color _aksen = Color(0xFFF5C64B);
const Color _teksTerang = Color(0xFFFBF5EE);
const Color _teksRedup = Color(0xFFBFB0A5);
const Color _gelap = Color(0xFF2A211C);
const Color _cokelatKaramel = Color(0xFFA8551D);

const List<({String nama, Color warna})> _bankVirtualAccount = [
  (nama: 'BCA', warna: Color(0xFF0060AF)),
  (nama: 'BNI', warna: Color(0xFFF15A22)),
  (nama: 'BRI', warna: Color(0xFF00529C)),
  (nama: 'Mandiri', warna: Color(0xFF003D79)),
  (nama: 'Permata', warna: Color(0xFF00A39D)),
];

enum _Kategori { qris, ewallet, virtualAccount, gerai, lainnya }

const List<String> _kataKunciEwallet = [
  'gopay',
  'dana',
  'ovo',
  'shopeepay',
  'linkaja',
  'ewallet',
  'e-wallet',
];

const List<String> _kataKunciVirtualAccount = [
  'xendit_va',
  'virtual',
  'transfer',
  'bca',
  'bni',
  'bri',
  'mandiri',
  'permata',
];

const List<String> _kataKunciGerai = [
  'alfamart',
  'indomaret',
  'gerai',
  'convenience',
];

_Kategori _kategoriDari(MetodePembayaran metode) {
  final teks = '${metode.kode} ${metode.nama}'.toLowerCase();

  if (teks.contains('qris')) return _Kategori.qris;
  if (_kataKunciEwallet.any((kata) => teks.contains(kata))) {
    return _Kategori.ewallet;
  }
  if (_kataKunciVirtualAccount.any((kata) => teks.contains(kata))) {
    return _Kategori.virtualAccount;
  }
  if (_kataKunciGerai.any((kata) => teks.contains(kata))) {
    return _Kategori.gerai;
  }

  return _Kategori.lainnya;
}

class _ItemKanal {
  const _ItemKanal({
    required this.metode,
    required this.label,
    required this.warna,
  });

  final MetodePembayaran metode;
  final String label;
  final Color warna;
}

class _Kelompok {
  const _Kelompok({
    required this.judul,
    required this.kategori,
    required this.item,
    this.tampilkanBank = false,
  });

  final String judul;
  final _Kategori kategori;
  final List<_ItemKanal> item;
  final bool tampilkanBank;
}

class _PopupMetodePembayaran extends StatefulWidget {
  const _PopupMetodePembayaran({
    required this.daftarMetode,
    required this.kodeTerpilih,
  });

  final List<MetodePembayaran> daftarMetode;
  final String? kodeTerpilih;

  @override
  State<_PopupMetodePembayaran> createState() => _PopupMetodePembayaranState();
}

class _PopupMetodePembayaranState extends State<_PopupMetodePembayaran> {
  void _pilih(MetodePembayaran metode) {
    Navigator.of(context).pop(metode.kode);
  }

  @override
  Widget build(BuildContext context) {
    final qris = <MetodePembayaran>[];
    final ewallet = <MetodePembayaran>[];
    final virtualAccount = <MetodePembayaran>[];
    final gerai = <MetodePembayaran>[];
    final lainnya = <MetodePembayaran>[];

    for (final metode in widget.daftarMetode) {
      switch (_kategoriDari(metode)) {
        case _Kategori.qris:
          qris.add(metode);
        case _Kategori.ewallet:
          ewallet.add(metode);
        case _Kategori.virtualAccount:
          virtualAccount.add(metode);
        case _Kategori.gerai:
          gerai.add(metode);
        case _Kategori.lainnya:
          lainnya.add(metode);
      }
    }

    final kelompok = <_Kelompok>[
      if (ewallet.isNotEmpty)
        _Kelompok(
          judul: 'E-Wallet',
          kategori: _Kategori.ewallet,
          item: _itemDari(ewallet),
        ),
      if (virtualAccount.isNotEmpty)
        _Kelompok(
          judul: 'Virtual Account',
          kategori: _Kategori.virtualAccount,
          item: _itemDari(virtualAccount),
          tampilkanBank: true,
        ),
      if (gerai.isNotEmpty)
        _Kelompok(
          judul: 'Convenience Store',
          kategori: _Kategori.gerai,
          item: _itemDari(gerai),
        ),
      if (lainnya.isNotEmpty)
        _Kelompok(
          judul: 'Metode Lain',
          kategori: _Kategori.lainnya,
          item: _itemDari(lainnya),
        ),
    ];

    final kategoriTerpilih = _kategoriTerpilih();
    final metodeQris = _metodeQris(qris);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Material(
        color: _latarLembar,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: _garisLembut,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _aksen,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Teks(
                      '5',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: _gelap,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Teks(
                      'Pilih Pembayaran',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: _teksTerang,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: Bahasa.t('Tutup'),
                    icon: const Icon(Icons.close_rounded, color: _teksRedup),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  4,
                  16,
                  18 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (metodeQris != null) ...[
                      _kartuQris(
                        metodeQris,
                        terpilih: metodeQris.kode == widget.kodeTerpilih,
                      ),
                      const SizedBox(height: 12),
                    ],
                    for (var i = 0; i < kelompok.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      _BagianKanal(
                        key: ValueKey(kelompok[i].judul),
                        judul: kelompok[i].judul,
                        item: kelompok[i].item,
                        kodeTerpilih: widget.kodeTerpilih,
                        tampilkanBank: kelompok[i].tampilkanBank,
                        terbukaAwal:
                            kategoriTerpilih == kelompok[i].kategori ||
                            (kategoriTerpilih == null && i == 0),
                        onPilih: _pilih,
                      ),
                    ],
                    if (metodeQris == null && kelompok.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Teks(
                          'Belum ada metode pembayaran yang aktif.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: _teksRedup),
                        ),
                      ),
                    const SizedBox(height: 14),
                    _catatanAman(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  MetodePembayaran? _metodeQris(List<MetodePembayaran> qris) {
    if (qris.isEmpty) return null;

    for (final metode in qris) {
      if (metode.kode == widget.kodeTerpilih) return metode;
    }

    return qris.first;
  }

  _Kategori? _kategoriTerpilih() {
    for (final metode in widget.daftarMetode) {
      if (metode.kode == widget.kodeTerpilih) {
        return _kategoriDari(metode);
      }
    }

    return null;
  }

  List<_ItemKanal> _itemDari(List<MetodePembayaran> daftar) {
    return [
      for (final metode in daftar)
        _ItemKanal(
          metode: metode,
          label: labelMetodePembayaran(metode),
          warna: warnaMetodePembayaran(metode),
        ),
    ];
  }

  Widget _kartuQris(MetodePembayaran metode, {required bool terpilih}) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: terpilih ? _aksen : _garisLembut,
          width: terpilih ? 1.6 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Material(
          color: _latarKartu,
          child: InkWell(
            onTap: () => _pilih(metode),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 64, 18),
                  child: Row(
                    children: [
                      const _LogoQris(),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                const Flexible(
                                  child: Teks(
                                    'QRIS',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: _teksTerang,
                                    ),
                                  ),
                                ),
                                if (terpilih) ...[
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    size: 16,
                                    color: _aksen,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Teks(
                              keteranganMetodePembayaran(metode),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                height: 1.3,
                                color: _teksRedup,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Teks(
                              'Tanpa biaya tambahan',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _aksen,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 10,
                  right: -46,
                  child: Transform.rotate(
                    angle: math.pi / 4,
                    child: Container(
                      width: 160,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      color: _aksen,
                      alignment: Alignment.center,
                      child: const Teks(
                        'BEST PRICE',
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                          color: Color(0xFF3A2A08),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _catatanAman() {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.lock_outline_rounded, size: 14, color: _teksRedup),
        SizedBox(width: 6),
        Expanded(
          child: Teks(
            'Pembayaran diproses aman melalui Xendit. Kamu akan diarahkan ke '
            'halaman pembayaran resmi.',
            style: TextStyle(fontSize: 10.5, height: 1.35, color: _teksRedup),
          ),
        ),
      ],
    );
  }
}

class _LogoQris extends StatelessWidget {
  const _LogoQris();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.qr_code_2_rounded, size: 24, color: Color(0xFFE31E24)),
          Teks(
            'QRIS',
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.2,
              color: _gelap,
            ),
          ),
        ],
      ),
    );
  }
}

class _BagianKanal extends StatefulWidget {
  const _BagianKanal({
    super.key,
    required this.judul,
    required this.item,
    required this.kodeTerpilih,
    required this.terbukaAwal,
    required this.onPilih,
    this.tampilkanBank = false,
  });

  final String judul;
  final List<_ItemKanal> item;
  final String? kodeTerpilih;
  final bool terbukaAwal;
  final bool tampilkanBank;
  final ValueChanged<MetodePembayaran> onPilih;

  @override
  State<_BagianKanal> createState() => _BagianKanalState();
}

class _BagianKanalState extends State<_BagianKanal> {
  late bool _terbuka = widget.terbukaAwal;

  bool get _adaTerpilih =>
      widget.item.any((item) => item.metode.kode == widget.kodeTerpilih);

  String get _ringkasan {
    for (final item in widget.item) {
      if (item.metode.kode == widget.kodeTerpilih) {
        return '${item.label} dipilih';
      }
    }

    return widget.item.map((item) => item.label).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _latarBagian,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _adaTerpilih ? _aksen.withValues(alpha: 0.55) : _garisLembut,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => setState(() => _terbuka = !_terbuka),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 13, 10, 13),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Teks(
                            widget.judul,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _teksTerang,
                            ),
                          ),
                          if (!_terbuka) ...[
                            const SizedBox(height: 3),
                            Teks(
                              _ringkasan,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: _adaTerpilih
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color: _adaTerpilih ? _aksen : _teksRedup,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: _terbuka ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 22,
                        color: _teksRedup,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _terbuka
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final item in widget.item)
                              _TileKanal(
                                item: item,
                                terpilih:
                                    item.metode.kode == widget.kodeTerpilih,
                                onTap: () => widget.onPilih(item.metode),
                              ),
                          ],
                        ),
                        if (widget.tampilkanBank) ...[
                          const SizedBox(height: 12),
                          const Teks(
                            'Bank tersedia',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: _teksRedup,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final bank in _bankVirtualAccount)
                                _LencanaBank(bank: bank),
                            ],
                          ),
                        ],
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _TileKanal extends StatelessWidget {
  const _TileKanal({
    required this.item,
    required this.terpilih,
    required this.onTap,
  });

  final _ItemKanal item;
  final bool terpilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: terpilih ? _aksen : Colors.white,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: item.warna,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Teks(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.1,
                    color: _gelap,
                  ),
                ),
              ),
              if (terpilih) ...[
                const SizedBox(width: 4),
                const Icon(Icons.check_rounded, size: 12, color: _gelap),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LencanaBank extends StatelessWidget {
  const _LencanaBank({required this.bank});

  final ({String nama, Color warna}) bank;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: bank.warna,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Teks(
            bank.nama,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: _teksRedup,
            ),
          ),
        ],
      ),
    );
  }
}
