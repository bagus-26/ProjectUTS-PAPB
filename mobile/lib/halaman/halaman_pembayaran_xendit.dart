import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../umum/tema_warna.dart';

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
  late final WebViewController _controller;
  bool _memuat = true;
  bool _galat = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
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
            if (hasil == null || !mounted) {
              return NavigationDecision.navigate;
            }

            Navigator.of(context).pop(hasil);
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.invoiceUrl));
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaWarna.latarHalaman(context),
      appBar: AppBar(
        backgroundColor: TemaWarna.latarHalaman(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Halaman Pembayaran',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: TemaWarna.teksIsi(context),
          ),
        ),
        centerTitle: true,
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
            const Text(
              'Halaman pembayaran tidak dapat dimuat.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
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
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
