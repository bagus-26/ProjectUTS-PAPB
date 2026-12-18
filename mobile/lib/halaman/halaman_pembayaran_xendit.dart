import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../umum/tema_warna.dart';
import '../umum/bahasa.dart';

/// Halaman pembayaran Xendit di dalam aplikasi (WebView).
///
/// Mengembalikan `true` bila Xendit mengarahkan ke halaman sukses, `false`
/// bila gagal, dan `null` bila pengguna menutup halaman sebelum selesai.
class HalamanPembayaranXendit extends StatefulWidget {
  final String invoiceUrl;

  const HalamanPembayaranXendit({super.key, required this.invoiceUrl});

  @override
  State<HalamanPembayaranXendit> createState() =>
      _HalamanPembayaranXenditState();
}

class _HalamanPembayaranXenditState extends State<HalamanPembayaranXendit> {
  static const MethodChannel _kanalSimpanGambar = MethodChannel(
    'com.kelompok1.makanyuk/simpan_gambar',
  );
  static const String _namaKanalJs = 'SimpanQrChannel';

  late final WebViewController _controller;
  bool _memuat = true;
  bool _galat = false;
  bool _sedangMenyimpanQr = false;
  Timer? _tenggatSimpanQr;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(_namaKanalJs, onMessageReceived: _pesanDariHalaman)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _memuat = true;
              _galat = false;
            });
          },
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() => _memuat = false);
          },
          onWebResourceError: (error) {
            if (!mounted || !(error.isForMainFrame ?? true)) return;
            setState(() {
              _memuat = false;
              _galat = true;
            });
          },
          onNavigationRequest: (permintaan) {
            final hasil = _hasilPembayaran(permintaan.url);
            if (hasil != null && mounted) {
              Navigator.of(context).pop(hasil);
              return NavigationDecision.prevent;
            }

            if (_urlMerupakanUnduhan(permintaan.url)) {
              unawaited(_tanganiUnduhanUrl(permintaan.url));
              return NavigationDecision.prevent;
            }

            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.invoiceUrl));
  }

  @override
  void dispose() {
    _tenggatSimpanQr?.cancel();
    super.dispose();
  }

  /// Halaman kembali dari Xendit memakai `/pembayaran/selesai` atau
  /// `/pembayaran/gagal` (lihat XenditService::urlKembali).
  bool? _hasilPembayaran(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;

    if (uri.path.endsWith('/pembayaran/selesai')) return true;
    if (uri.path.endsWith('/pembayaran/gagal')) return false;

    return null;
  }

  bool _urlMerupakanUnduhan(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;

    if (url.startsWith('blob:') || url.startsWith('data:')) return true;

    final jalur = uri.path.toLowerCase();
    const ekstensi = [
      '.png',
      '.jpg',
      '.jpeg',
      '.webp',
      '.gif',
      '.bmp',
      '.svg',
      '.pdf',
    ];
    if (ekstensi.any(jalur.endsWith)) return true;

    final kueri = uri.queryParameters.entries.map(
      (entri) => '${entri.key}=${entri.value}'.toLowerCase(),
    );
    return kueri.any(
      (item) => item.contains('download') || item.contains('unduh'),
    );
  }

  Future<void> _simpanQrDariHalaman() async {
    if (_sedangMenyimpanQr) return;
    _mulaiMenyimpanQr();

    try {
      await _controller.runJavaScript(_skripCariQr);
    } catch (_) {
      _selesaiMenyimpanQr('QR tidak dapat diambil dari halaman pembayaran.');
    }
  }

  Future<void> _tanganiUnduhanUrl(String url) async {
    if (url.startsWith('data:')) {
      final payload = _uraikanDataUrl(url);
      if (payload == null) {
        _selesaiMenyimpanQr('Data QR tidak valid.');
        return;
      }
      await _prosesPayloadSimpanQr(payload);
      return;
    }

    _mulaiMenyimpanQr();

    try {
      if (url.startsWith('blob:')) {
        await _controller.runJavaScript('''
          (async () => {
            try {
              const respon = await fetch(${jsonEncode(url)});
              const blob = await respon.blob();
              const pembaca = new FileReader();
              pembaca.onloadend = () => {
                const hasil = String(pembaca.result || '');
                const koma = hasil.indexOf(',');
                if (koma < 0) {
                  window.$_namaKanalJs.postMessage(JSON.stringify({
                    galat: 'Gambar QR tidak dapat dibaca.',
                  }));
                  return;
                }
                window.$_namaKanalJs.postMessage(JSON.stringify({
                  data: hasil.substring(koma + 1),
                  mime: blob.type || 'image/png',
                }));
              };
              pembaca.onerror = () => window.$_namaKanalJs.postMessage(
                JSON.stringify({ galat: 'Gambar QR tidak dapat dibaca.' }),
              );
              pembaca.readAsDataURL(blob);
            } catch (e) {
              window.$_namaKanalJs.postMessage(
                JSON.stringify({ galat: String(e) }),
              );
            }
          })();
        ''');
        return;
      }

      await _unduhDanSimpanGambar(url);
    } catch (_) {
      _selesaiMenyimpanQr('QR gagal diunduh. Coba lagi.');
    }
  }

  void _mulaiMenyimpanQr() {
    if (!mounted) return;
    _tenggatSimpanQr?.cancel();
    setState(() => _sedangMenyimpanQr = true);
    _tenggatSimpanQr = Timer(const Duration(seconds: 12), () {
      if (!mounted || !_sedangMenyimpanQr) return;
      _selesaiMenyimpanQr('Waktu menyimpan QR habis. Coba lagi.');
    });
  }

  void _selesaiMenyimpanQr(String pesan) {
    _tenggatSimpanQr?.cancel();
    if (!mounted) return;
    if (_sedangMenyimpanQr) {
      setState(() => _sedangMenyimpanQr = false);
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          content: Teks(pesan),
        ),
      );
  }

  void _pesanDariHalaman(JavaScriptMessage pesan) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(pesan.message) as Map<String, dynamic>;
    } catch (_) {
      data = const {'galat': 'Format data QR tidak valid.'};
    }

    unawaited(_prosesPayloadSimpanQr(data));
  }

  Future<void> _prosesPayloadSimpanQr(Map<String, dynamic> data) async {
    if (!_sedangMenyimpanQr) {
      _mulaiMenyimpanQr();
    }

    try {
      final dataBase64 = data['data'];
      if (dataBase64 is String && dataBase64.trim().isNotEmpty) {
        final bytes = base64Decode(dataBase64.trim());
        final mime = data['mime']?.toString() ?? 'image/png';
        await _simpanGambarKeGaleri(bytes, mime);
        _selesaiMenyimpanQr('QR berhasil disimpan ke galeri.');
        return;
      }

      final url = data['url'];
      if (url is String && url.trim().isNotEmpty) {
        await _unduhDanSimpanGambar(url.trim());
        _selesaiMenyimpanQr('QR berhasil disimpan ke galeri.');
        return;
      }

      final galat = data['galat']?.toString().trim();
      _selesaiMenyimpanQr(
        galat == null || galat.isEmpty
            ? 'QR tidak ditemukan di halaman ini.'
            : galat,
      );
    } catch (_) {
      _selesaiMenyimpanQr('Gagal menyimpan QR. Coba lagi.');
    }
  }

  Map<String, dynamic>? _uraikanDataUrl(String url) {
    final koma = url.indexOf(',');
    if (koma < 0) return null;

    final kepala = url.substring(0, koma);
    final isi = url.substring(koma + 1);
    final mime =
        RegExp(r'^data:([^;,]+)').firstMatch(kepala)?.group(1) ?? 'image/png';

    if (kepala.contains(';base64')) {
      return {'data': isi, 'mime': mime};
    }

    return {
      'data': base64Encode(utf8.encode(Uri.decodeComponent(isi))),
      'mime': mime,
    };
  }

  Future<void> _unduhDanSimpanGambar(String url) async {
    final dio = Dio();
    final respon = await dio.get<List<int>>(
      url,
      options: Options(
        responseType: ResponseType.bytes,
        followRedirects: true,
        validateStatus: (status) =>
            status != null && status >= 200 && status < 400,
      ),
    );

    final bytes = respon.data;
    if (bytes == null || bytes.isEmpty) {
      throw StateError('Berkas QR kosong.');
    }

    final mime =
        respon.headers.value('content-type')?.split(';').first ?? 'image/png';
    await _simpanGambarKeGaleri(bytes, mime);
  }

  Future<void> _simpanGambarKeGaleri(List<int> bytes, String mime) async {
    final ekstensi = switch (mime.toLowerCase()) {
      'image/jpeg' || 'image/jpg' => 'jpg',
      'image/webp' => 'webp',
      'image/gif' => 'gif',
      'image/svg+xml' => 'svg',
      _ => 'png',
    };
    final nama = 'qris-${DateTime.now().millisecondsSinceEpoch}.$ekstensi';

    await _kanalSimpanGambar.invokeMethod<String>('simpanGambar', {
      'data': base64Encode(bytes),
      'mime': mime,
      'nama': nama,
    });
  }

  static const String _skripCariQr =
      '''
    (async () => {
      const kirim = (objek) => {
        try {
          window.$_namaKanalJs.postMessage(JSON.stringify(objek));
        } catch (_) {}
      };

      try {
        const dokumen = [document];
        document.querySelectorAll('iframe').forEach((bingkai) => {
          try {
            if (bingkai.contentDocument) dokumen.push(bingkai.contentDocument);
          } catch (_) {}
        });

        const tambahKandidat = (el, sumberCadangan) => {
          const kotak = el.getBoundingClientRect();
          if (kotak.width < 90 || kotak.height < 90) return;
          const rasio = kotak.width / kotak.height;
          if (rasio < 0.6 || rasio > 1.65) return;

          const gaya = window.getComputedStyle(el);
          if (gaya.visibility === 'hidden' || gaya.display === 'none') return;

          const teks = [
            el.getAttribute('alt') || '',
            el.getAttribute('src') || '',
            el.getAttribute('aria-label') || '',
            el.getAttribute('role') || '',
            el.id || '',
            String(el.className || ''),
            sumberCadangan || '',
          ].join(' ').toLowerCase();

          let skor = kotak.width * kotak.height;
          if (teks.includes('qr')) skor *= 6;
          if (el.tagName.toLowerCase() === 'canvas') skor *= 1.5;
          kandidat.push({ el, skor, sumber: sumberCadangan || null });
        };

        const kandidat = [];
        for (const doc of dokumen) {
          doc.querySelectorAll('img, canvas, svg').forEach((el) => {
            tambahKandidat(el, null);
          });
          doc.querySelectorAll('div, figure, span, a, button').forEach((el) => {
            const latar = window.getComputedStyle(el).backgroundImage;
            if (!latar || latar === 'none' || !latar.includes('url(')) return;
            const cocokUrl = latar.match(/url\\(["']?([^"')]+)["']?\\)/);
            if (cocokUrl && cocokUrl[1]) tambahKandidat(el, cocokUrl[1]);
          });
        }

        kandidat.sort((a, b) => b.skor - a.skor);
        if (kandidat.length === 0) {
          kirim({ galat: 'QR tidak ditemukan di halaman ini.' });
          return;
        }

        const terpilih = kandidat[0];
        const el = terpilih.el;
        const tag = el.tagName.toLowerCase();

        if (tag === 'canvas') {
          const dataUrl = el.toDataURL('image/png');
          kirim({ data: dataUrl.split(',')[1], mime: 'image/png' });
          return;
        }

        if (tag === 'svg') {
          const svgTeks = new XMLSerializer().serializeToString(el);
          const svgUrl = 'data:image/svg+xml;base64,' +
            btoa(unescape(encodeURIComponent(svgTeks)));
          const gambar = new Image();
          await new Promise((selesai, gagal) => {
            gambar.onload = selesai;
            gambar.onerror = gagal;
            gambar.src = svgUrl;
          });
          const ukuran = Math.max(el.getBoundingClientRect().width, 512);
          const kanvas = document.createElement('canvas');
          kanvas.width = ukuran;
          kanvas.height = ukuran;
          kanvas.getContext('2d').drawImage(gambar, 0, 0, ukuran, ukuran);
          kirim({
            data: kanvas.toDataURL('image/png').split(',')[1],
            mime: 'image/png',
          });
          return;
        }

        const sumber = terpilih.sumber || el.currentSrc || el.src || '';
        if (sumber.startsWith('data:')) {
          const cocok = sumber.match(/^data:([^;,]+)?(?:;base64)?,(.*)\$/s);
          if (cocok && sumber.includes(';base64')) {
            kirim({ data: cocok[2], mime: cocok[1] || 'image/png' });
            return;
          }
        }

        if (!sumber) {
          kirim({ galat: 'Gambar QR tidak memiliki sumber yang dapat diunduh.' });
          return;
        }

        try {
          const respon = await fetch(sumber);
          const blob = await respon.blob();
          const pembaca = new FileReader();
          pembaca.onloadend = () => {
            const hasil = String(pembaca.result || '');
            const koma = hasil.indexOf(',');
            if (koma < 0) {
              kirim({ galat: 'Gambar QR tidak dapat dibaca.' });
              return;
            }
            kirim({
              data: hasil.substring(koma + 1),
              mime: blob.type || 'image/png',
            });
          };
          pembaca.onerror = () =>
            kirim({ galat: 'Gambar QR tidak dapat dibaca.' });
          pembaca.readAsDataURL(blob);
        } catch (_) {
          kirim({ url: sumber });
        }
      } catch (e) {
        kirim({ galat: String(e) });
      }
    })();
  ''';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaWarna.latarHalaman(context),
      appBar: AppBar(
        backgroundColor: TemaWarna.latarHalaman(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Teks(
          'Halaman Pembayaran',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: TemaWarna.teksIsi(context),
          ),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: IconButton(
              tooltip: Bahasa.t('Simpan QR ke galeri'),
              onPressed: _galat || _sedangMenyimpanQr
                  ? null
                  : _simpanQrDariHalaman,
              icon: _sedangMenyimpanQr
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_rounded),
            ),
          ),
        ],
      ),
      body: _galat ? _bangunGalat() : _bangunWebView(),
    );
  }

  Widget _bangunWebView() {
    return Stack(
      children: [
        WebViewWidget(controller: _controller),
        if (_memuat) const LinearProgressIndicator(minHeight: 2),
      ],
    );
  }

  Widget _bangunGalat() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 52,
              color: TemaWarna.merahHabis,
            ),
            const SizedBox(height: 12),
            const Teks(
              'Halaman pembayaran tidak dapat dimuat.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Teks(
              'Periksa koneksi internet, lalu coba lagi.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: TemaWarna.teksSekunder),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _galat = false;
                  _memuat = true;
                });
                _controller.reload();
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Teks('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
