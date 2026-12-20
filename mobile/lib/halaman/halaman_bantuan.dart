import 'dart:async';

import 'package:flutter/material.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../model/info_toko.dart';
import '../model/pesan_dukungan.dart';
import '../umum/tema_warna.dart';
import '../widget/tampilan_galat.dart';
import '../widget/tampilan_muat.dart';
import '../umum/bahasa.dart';

/// Pusat Bantuan: percakapan dua arah dengan CS MakanYuk!.
///
/// * `GET /api/support/messages` setiap 5 detik (polling).
/// * `POST /api/support/messages` untuk mengirim pesan.
/// * Balasan admin otomatis membuat notifikasi lonceng di aplikasi.
class HalamanBantuan extends StatefulWidget {
  const HalamanBantuan({super.key});

  @override
  State<HalamanBantuan> createState() => _HalamanBantuanState();
}

class _HalamanBantuanState extends State<HalamanBantuan>
    with WidgetsBindingObserver {
  static const List<String> _templatCepat = [
    'Pesanan saya belum sampai',
    'Bagaimana cara memakai voucher?',
    'Saya ingin mengubah alamat pengiriman',
  ];

  final LayananApi _api = LayananApi();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();

  Timer? _polling;
  List<PesanDukungan> _pesan = [];
  InfoToko? _infoToko;
  String? _galat;
  bool _memuat = true;
  bool _mengirim = false;
  int _jumlahTerakhir = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _muatPesan();
    unawaited(_muatInfoToko());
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
      unawaited(_muatPesan(tampilkanMemuat: false));
    }
    _polling = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(_muatPesan(tampilkanMemuat: false)),
    );
  }

  void _hentikanPolling() {
    _polling?.cancel();
    _polling = null;
  }

  Future<void> _muatInfoToko() async {
    try {
      final info = await _api.ambilInfoToko();
      if (!mounted) return;
      setState(() => _infoToko = info);
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hentikanPolling();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _muatPesan({bool tampilkanMemuat = true}) async {
    if (tampilkanMemuat && mounted) {
      setState(() {
        _memuat = true;
        _galat = null;
      });
    }

    try {
      final pesan = await _api.ambilPesanDukungan();
      if (!mounted) return;
      final bertambah = pesan.length != _jumlahTerakhir;
      setState(() {
        _pesan = pesan;
        _jumlahTerakhir = pesan.length;
        _memuat = false;
        _galat = null;
      });
      if (bertambah && tampilkanMemuat) {
        _gulirKeBawah();
      }
    } on GalatApi catch (galat) {
      if (!mounted || !tampilkanMemuat) return;
      setState(() {
        _galat = galat.pesan;
        _memuat = false;
      });
    } catch (_) {
      if (!mounted || !tampilkanMemuat) return;
      setState(() {
        _galat = 'Pesan bantuan tidak dapat dimuat. Coba lagi.';
        _memuat = false;
      });
    }
  }

  Future<void> _kirim() async {
    if (_mengirim) return;

    final teks = _controller.text.trim();
    if (teks.isEmpty) return;

    setState(() => _mengirim = true);

    try {
      final pesan = await _api.kirimPesanDukungan(teks);
      if (!mounted) return;
      _controller.clear();
      setState(() {
        _pesan = [..._pesan, pesan];
        _jumlahTerakhir = _pesan.length;
      });
      _gulirKeBawah();
    } on GalatApi catch (galat) {
      _tampilkanPesan(galat.pesan);
    } catch (_) {
      _tampilkanPesan('Pesan gagal dikirim. Coba lagi.');
    } finally {
      if (mounted) setState(() => _mengirim = false);
    }
  }

  void _gulirKeBawah() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  void _tampilkanPesan(String pesan) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Teks(pesan)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaWarna.latarHalaman(context),
      appBar: AppBar(
        backgroundColor: TemaWarna.latarHalaman(context),
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Teks(
              'Pusat Bantuan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            Teks(
              'CS MakanYuk! • Online',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: TemaWarna.hijauBuka,
              ),
            ),
          ],
        ),
      ),
      body: _bangunIsi(),
    );
  }

  Widget _bangunIsi() {
    if (_memuat) {
      return const TampilanMuat(pesan: 'Menyiapkan ruang chat...');
    }

    if (_galat != null) {
      return TampilanGalat(
        pesanKustom: _galat,
        saatCobaLagi: _muatPesan,
      );
    }

    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: TemaWarna.latarAksenLembut(context),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: TemaWarna.aksenHarga(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Teks(
                  _infoToko != null
                      ? 'Tim CS membalas pukul ${_infoToko!.rentangJam} (${Bahasa.t(_infoToko!.labelStatus)}). Balasan masuk ke lonceng notifikasi.'
                      : 'Tim CS membalas pada jam operasional toko. Balasan masuk ke lonceng notifikasi.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: TemaWarna.teksJudul(context),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _pesan.isEmpty
              ? _bangunKosong()
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  itemCount: _pesan.length,
                  itemBuilder: (context, index) =>
                      _gelembung(_pesan[index]),
                ),
        ),
        if (_pesan.isEmpty) _bilahTemplatCepat(),
        _bangunInput(),
      ],
    );
  }

  Widget _bangunKosong() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 86,
              height: 86,
              decoration: BoxDecoration(
                color: TemaWarna.latarAksenLembut(context),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.support_agent_rounded,
                size: 44,
                color: TemaWarna.aksenHarga(context),
              ),
            ),
            const SizedBox(height: 16),
            Teks(
              'Ada yang bisa kami bantu?',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: TemaWarna.teksIsi(context),
              ),
            ),
            const SizedBox(height: 6),
            Teks(
              'Tulis pesanmu di bawah. Tim CS MakanYuk! akan segera membalas.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: TemaWarna.teksRedup(context)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bilahTemplatCepat() {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _templatCepat.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final teks = _templatCepat[index];
          return ActionChip(
            backgroundColor: TemaWarna.latarKartu(context),
            side: BorderSide(color: TemaWarna.garisBatas(context)),
            label: Teks(
              teks,
              style: TextStyle(
                fontSize: 11.5,
                color: TemaWarna.teksJudul(context),
              ),
            ),
            onPressed: () {
              _controller.text = teks;
              setState(() {});
            },
          );
        },
      ),
    );
  }

  Widget _gelembung(PesanDukungan pesan) {
    final bool dariAdmin = pesan.dariAdmin;
    final bool gelap = !dariAdmin;

    return Align(
      alignment: dariAdmin ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.76,
        ),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: gelap ? TemaWarna.cokelatPekat : TemaWarna.latarKartu(context),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(dariAdmin ? 4 : 16),
            bottomRight: Radius.circular(dariAdmin ? 16 : 4),
          ),
          border: dariAdmin
              ? Border.all(color: TemaWarna.garisBatas(context))
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (dariAdmin)
              Teks(
                'CS MakanYuk!',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: TemaWarna.aksenHarga(context),
                ),
              ),
            Teks(
              pesan.pesan,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: gelap ? Colors.white : TemaWarna.teksIsi(context),
              ),
            ),
            const SizedBox(height: 3),
            Teks(
              pesan.waktu,
              style: TextStyle(
                fontSize: 9.5,
                color: gelap ? Colors.white70 : TemaWarna.teksRedup(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bangunInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: TemaWarna.latarPermukaan(context),
        border: Border(top: BorderSide(color: TemaWarna.garisBatas(context))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                enabled: !_mengirim,
                minLines: 1,
                maxLines: 4,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: Bahasa.t('Tulis pesan untuk CS...'),
                  counterText: '',
                  isDense: true,
                  filled: true,
                  fillColor: TemaWarna.latarInput(context),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (_) => _kirim(),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 44,
              height: 44,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: TemaWarna.cokelatPekat,
                  shape: const CircleBorder(),
                  padding: EdgeInsets.zero,
                ),
                onPressed: _mengirim ? null : _kirim,
                child: _mengirim
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 19),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
