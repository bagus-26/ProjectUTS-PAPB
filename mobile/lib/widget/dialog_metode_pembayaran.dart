import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model/metode_pembayaran.dart';
import '../umum/tema_warna.dart';
import '../umum/bahasa.dart';

/// Dialog "Metode pembayaran" di halaman profil.
///
/// Tampilan mengikuti dialog daftar sederhana (judul, baris bertanda centang
/// hijau, tombol Tutup). Isi daftar mengacu pada katalog kanal pembayaran:
/// QRIS, E-Wallet, Virtual Account, Convenience Store, dan Kartu Kredit / Debit.
Future<void> tampilkanDialogMetodePembayaran({
  required BuildContext context,
  required List<MetodePembayaran> daftarMetode,
  String? nomorKartuTersimpan,
  ValueChanged<String>? onKartuDisimpan,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _DialogMetodePembayaran(
      daftarMetode: daftarMetode,
      nomorKartuTersimpan: nomorKartuTersimpan,
      onKartuDisimpan: onKartuDisimpan,
    ),
  );
}

enum _KategoriMetode { qris, ewallet, virtualAccount, gerai, kartu, lainnya }

_KategoriMetode _kategoriMetode(MetodePembayaran metode) {
  final teks = '${metode.kode} ${metode.nama}'.toLowerCase();

  if (teks.contains('qris')) return _KategoriMetode.qris;
  if (teks.contains('kartu') ||
      teks.contains('credit') ||
      teks.contains('kredit') ||
      teks.contains('debit')) {
    return _KategoriMetode.kartu;
  }
  if (const [
    'gopay',
    'dana',
    'ovo',
    'shopeepay',
    'linkaja',
    'ewallet',
    'e-wallet',
  ].any(teks.contains)) {
    return _KategoriMetode.ewallet;
  }
  if (const [
    'virtual',
    'transfer',
    'va',
    'bca',
    'bni',
    'bri',
    'mandiri',
    'permata',
  ].any(teks.contains)) {
    return _KategoriMetode.virtualAccount;
  }
  if (const [
    'alfamart',
    'indomaret',
    'gerai',
    'convenience',
  ].any(teks.contains)) {
    return _KategoriMetode.gerai;
  }

  return _KategoriMetode.lainnya;
}

class _BarisMetode {
  const _BarisMetode({
    required this.label,
    this.bisaAturKartu = false,
    this.kodeKartu,
  });

  final String label;
  final bool bisaAturKartu;
  final String? kodeKartu;
}

List<_BarisMetode> _susunBarisMetode(List<MetodePembayaran> daftarMetode) {
  final aktif = daftarMetode.where((metode) => metode.aktif).toList();
  final perKategori = <_KategoriMetode, List<MetodePembayaran>>{};

  for (final metode in aktif) {
    perKategori.putIfAbsent(_kategoriMetode(metode), () => []).add(metode);
  }

  String labelKategori(
    _KategoriMetode kategori,
    List<MetodePembayaran> metode, {
    required String bawaan,
    required String kunciInduk,
  }) {
    for (final item in metode) {
      if (item.kode.toLowerCase().contains(kunciInduk) ||
          item.nama.toLowerCase().contains(kunciInduk)) {
        return item.nama.isEmpty ? bawaan : item.nama;
      }
    }

    final namaAnak = metode
        .map((item) => item.nama.trim())
        .where((nama) => nama.isNotEmpty)
        .toList();
    if (namaAnak.isNotEmpty) return namaAnak.join(', ');

    return bawaan;
  }

  final baris = <_BarisMetode>[];

  final qris = perKategori[_KategoriMetode.qris];
  if (qris != null && qris.isNotEmpty) {
    final nama = qris.first.nama.trim();
    baris.add(
      _BarisMetode(
        label: nama.isEmpty
            ? 'QRIS (GoPay, OVO, DANA, ShopeePay)'
            : (nama.toLowerCase() == 'qris'
                  ? 'QRIS (GoPay, OVO, DANA, ShopeePay)'
                  : nama),
      ),
    );
  }

  final ewallet = perKategori[_KategoriMetode.ewallet];
  if (ewallet != null && ewallet.isNotEmpty) {
    baris.add(
      _BarisMetode(
        label: labelKategori(
          _KategoriMetode.ewallet,
          ewallet,
          bawaan: 'E-Wallet (OVO, DANA, ShopeePay, LinkAja)',
          kunciInduk: 'ewallet',
        ),
      ),
    );
  }

  final virtualAccount = perKategori[_KategoriMetode.virtualAccount];
  if (virtualAccount != null && virtualAccount.isNotEmpty) {
    baris.add(
      _BarisMetode(
        label: labelKategori(
          _KategoriMetode.virtualAccount,
          virtualAccount,
          bawaan: 'Virtual Account Bank',
          kunciInduk: 'va',
        ),
      ),
    );
  }

  final gerai = perKategori[_KategoriMetode.gerai];
  if (gerai != null && gerai.isNotEmpty) {
    baris.add(
      _BarisMetode(
        label: labelKategori(
          _KategoriMetode.gerai,
          gerai,
          bawaan: 'Convenience Store (Alfamart, Indomaret)',
          kunciInduk: 'gerai',
        ),
      ),
    );
  }

  final kartu = perKategori[_KategoriMetode.kartu];
  if (kartu != null && kartu.isNotEmpty) {
    final nama = kartu.first.nama.trim();
    baris.add(
      _BarisMetode(
        label: nama.isEmpty ? 'Kartu Kredit / Debit' : nama,
        bisaAturKartu: true,
        kodeKartu: kartu.first.kode,
      ),
    );
  }

  final lainnya = perKategori[_KategoriMetode.lainnya];
  if (lainnya != null) {
    for (final metode in lainnya) {
      final nama = metode.nama.trim();
      baris.add(_BarisMetode(label: nama.isEmpty ? metode.kode : nama));
    }
  }

  return baris;
}

class _DialogMetodePembayaran extends StatefulWidget {
  const _DialogMetodePembayaran({
    required this.daftarMetode,
    this.nomorKartuTersimpan,
    this.onKartuDisimpan,
  });

  final List<MetodePembayaran> daftarMetode;
  final String? nomorKartuTersimpan;
  final ValueChanged<String>? onKartuDisimpan;

  @override
  State<_DialogMetodePembayaran> createState() =>
      _DialogMetodePembayaranState();
}

class _DialogMetodePembayaranState extends State<_DialogMetodePembayaran> {
  String? _nomorKartuTersimpan;

  @override
  void initState() {
    super.initState();
    _nomorKartuTersimpan = widget.nomorKartuTersimpan;
  }

  Future<void> _aturKartu(String kodeKartu) async {
    final hasil = await showDialog<_DataKartu>(
      context: context,
      builder: (context) => _DialogKartuKredit(kodeKartu: kodeKartu),
    );
    if (hasil == null || !mounted) return;

    setState(() => _nomorKartuTersimpan = hasil.empatDigitTerakhir);
    widget.onKartuDisimpan?.call(hasil.empatDigitTerakhir);
  }

  @override
  Widget build(BuildContext context) {
    final baris = _susunBarisMetode(widget.daftarMetode);

    return AlertDialog(
      title: const Teks('Metode pembayaran'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (baris.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Teks('Belum ada metode pembayaran yang aktif.'),
              )
            else
              for (final item in baris) _barisMetode(context, item),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Teks('Tutup'),
        ),
      ],
    );
  }

  Widget _barisMetode(BuildContext context, _BarisMetode item) {
    final isi = Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.check_circle_rounded,
              size: 18,
              color: TemaWarna.hijauBuka,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Teks(item.label),
                if (item.bisaAturKartu &&
                    _nomorKartuTersimpan != null &&
                    _nomorKartuTersimpan!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Teks(
                      'Kartu tersimpan •••• $_nomorKartuTersimpan',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: TemaWarna.teksRedup(context),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (item.bisaAturKartu)
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 1),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: TemaWarna.teksRedup(context),
              ),
            ),
        ],
      ),
    );

    if (!item.bisaAturKartu) return isi;

    return InkWell(
      onTap: () => _aturKartu(item.kodeKartu ?? 'xendit_kartu'),
      borderRadius: BorderRadius.circular(8),
      child: isi,
    );
  }
}

class _DataKartu {
  const _DataKartu({required this.empatDigitTerakhir});

  final String empatDigitTerakhir;
}

class _DialogKartuKredit extends StatefulWidget {
  const _DialogKartuKredit({required this.kodeKartu});

  final String kodeKartu;

  @override
  State<_DialogKartuKredit> createState() => _DialogKartuKreditState();
}

class _DialogKartuKreditState extends State<_DialogKartuKredit> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();
  final TextEditingController _nomorController = TextEditingController();
  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _kedaluwarsaController = TextEditingController();
  final TextEditingController _cvvController = TextEditingController();

  @override
  void dispose() {
    _nomorController.dispose();
    _namaController.dispose();
    _kedaluwarsaController.dispose();
    _cvvController.dispose();
    super.dispose();
  }

  void _simpan() {
    if (!(_kunciForm.currentState?.validate() ?? false)) return;

    final digit = _nomorController.text.replaceAll(RegExp(r'\D'), '');
    Navigator.of(context)
        .pop(_DataKartu(empatDigitTerakhir: digit.substring(digit.length - 4)));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Teks('Kartu Kredit / Debit'),
      content: SingleChildScrollView(
        child: Form(
          key: _kunciForm,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _nomorController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: [PemformatNomorKartu()],
                autofillHints: const [AutofillHints.creditCardNumber],
                decoration: InputDecoration(
                  labelText: Bahasa.t('Nomor kartu'),
                  hintText: Bahasa.t('1234 5678 9012 3456'),
                  prefixIcon: Icon(Icons.credit_card_rounded),
                ),
                validator: (nilai) {
                  final nomor = nilai ?? '';
                  if (nomor.trim().isEmpty) {
                    return Bahasa.t('Nomor kartu wajib diisi.');
                  }
                  if (!nomorKartuValid(nomor)) {
                    return Bahasa.t('Nomor kartu tidak valid.');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _namaController,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.creditCardName],
                decoration: InputDecoration(
                  labelText: Bahasa.t('Nama pada kartu'),
                  hintText: Bahasa.t('NAMA PEMEGANG KARTU'),
                ),
                validator: (nilai) {
                  if ((nilai ?? '').trim().length < 2) {
                    return Bahasa.t('Nama pada kartu wajib diisi.');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _kedaluwarsaController,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [PemformatKedaluwarsaKartu()],
                      autofillHints: const [
                        AutofillHints.creditCardExpirationDate,
                      ],
                      decoration: InputDecoration(
                        labelText: Bahasa.t('Masa berlaku'),
                        hintText: Bahasa.t('MM/YY'),
                      ),
                      validator: (nilai) =>
                          validasiKedaluwarsaKartu(nilai ?? ''),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _cvvController,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      obscureText: true,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      autofillHints: const [
                        AutofillHints.creditCardSecurityCode,
                      ],
                      decoration: InputDecoration(
                        labelText: Bahasa.t('CVV'),
                        hintText: Bahasa.t('123'),
                      ),
                      validator: (nilai) {
                        final cvv = (nilai ?? '').trim();
                        if (cvv.length < 3) {
                          return Bahasa.t('CVV 3–4 digit.');
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) => _simpan(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Teks(
                'Hanya 4 digit terakhir nomor kartu yang disimpan di perangkat.',
                style: TextStyle(
                  fontSize: 11,
                  color: TemaWarna.teksRedup(context),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Teks('Batal'),
        ),
        FilledButton(onPressed: _simpan, child: const Teks('Simpan')),
      ],
    );
  }
}

/// Memformat nomor kartu menjadi kelompok 4 digit, maksimal 19 digit.
class PemformatNomorKartu extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digit = newValue.text.replaceAll(RegExp(r'\D'), '');
    final terbatas = digit.length > 19 ? digit.substring(0, 19) : digit;
    final buffer = StringBuffer();

    for (var i = 0; i < terbatas.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' ');
      buffer.write(terbatas[i]);
    }

    final teks = buffer.toString();
    return TextEditingValue(
      text: teks,
      selection: TextSelection.collapsed(offset: teks.length),
    );
  }
}

/// Memformat masa berlaku kartu menjadi `MM/YY`.
class PemformatKedaluwarsaKartu extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digit = newValue.text.replaceAll(RegExp(r'\D'), '');
    final terbatas = digit.length > 4 ? digit.substring(0, 4) : digit;
    final teks = terbatas.length > 2
        ? '${terbatas.substring(0, 2)}/${terbatas.substring(2)}'
        : terbatas;

    return TextEditingValue(
      text: teks,
      selection: TextSelection.collapsed(offset: teks.length),
    );
  }
}

/// Validasi nomor kartu dengan panjang 13–19 digit dan algoritma Luhn.
bool nomorKartuValid(String nomor) {
  final digit = nomor.replaceAll(RegExp(r'\D'), '');
  if (digit.length < 13 || digit.length > 19) return false;
  if (!RegExp(r'^\d+$').hasMatch(digit)) return false;

  var jumlah = 0;
  var ganda = false;

  for (var i = digit.length - 1; i >= 0; i--) {
    var nilai = int.parse(digit[i]);
    if (ganda) {
      nilai *= 2;
      if (nilai > 9) nilai -= 9;
    }
    jumlah += nilai;
    ganda = !ganda;
  }

  return jumlah % 10 == 0;
}

/// Mengembalikan pesan galat masa berlaku kartu, atau `null` bila valid.
String? validasiKedaluwarsaKartu(String teks, {DateTime? sekarang}) {
  final digit = teks.replaceAll(RegExp(r'\D'), '');
  if (digit.length != 4) return Bahasa.t('Gunakan format MM/YY.');

  final bulan = int.parse(digit.substring(0, 2));
  final tahun = 2000 + int.parse(digit.substring(2));

  if (bulan < 1 || bulan > 12) return Bahasa.t('Bulan tidak valid.');

  final kini = sekarang ?? DateTime.now();
  final akhirBulan = DateTime(tahun, bulan + 1, 0, 23, 59, 59);
  if (akhirBulan.isBefore(kini)) return Bahasa.t('Kartu sudah kedaluwarsa.');

  return null;
}
