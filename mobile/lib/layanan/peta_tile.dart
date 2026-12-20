import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;

/// Identitas aplikasi yang dikirim saat meminta tile peta.
///
/// Kebijakan penggunaan tile OpenStreetMap mewajibkan User-Agent yang jelas
/// (bukan User-Agent bawaan pustaka HTTP). Nama paket harus sama dengan
/// `applicationId` Android aplikasi.
const String agenPeta = 'MakanYuk/1.0 (com.kelompok1.makanyuk)';

/// Batas waktu satu permintaan tile agar peta tidak menunggu tanpa akhir.
const Duration batasWaktuTile = Duration(seconds: 6);

const List<String> _subdomainCarto = <String>['a', 'b', 'c', 'd'];

typedef PanggilanTile = void Function();

/// Penyedia tile peta dengan cadangan dan cache gambar bawaan Flutter.
///
/// * Sumber utama: tile OpenStreetMap (`tile.openstreetmap.org`).
/// * Cadangan: dua subdomain CARTO bila tile OSM gagal/timeout.
/// * Hasil yang berhasil diunduh ikut tersimpan di `ImageCache` Flutter
///   (kunci [GambarTilePeta] hanya memakai URL utama), sehingga peta yang
///   dibangun ulang setelah berpindah halaman tidak mengunduh tile yang sama
///   berulang kali. Ini penting karena layanan tile gratis membatasi pemakaian
///   berdasarkan kebijakan penggunaan, bukan kuota API berbayar.
class PenyediaTilePeta extends TileProvider {
  PenyediaTilePeta({
    this.onBerhasil,
    this.onGagal,
    Map<String, String>? headers,
  }) : super(headers: <String, String>{...?headers});

  final PanggilanTile? onBerhasil;
  final PanggilanTile? onGagal;

  /// Satu klien dipakai bersama agar koneksi HTTP dapat digunakan ulang.
  /// Klien sengaja tidak ditutup ketika satu [TileLayer] dibuang, karena
  /// pengguna dapat membuka peta lagi di halaman lain.
  static final http.Client _klien = http.Client();

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final z = coordinates.z;
    final x = coordinates.x;
    final y = coordinates.y;
    final urlUtama = 'https://tile.openstreetmap.org/$z/$x/$y.png';

    // Sebarkan permintaan cadangan ke subdomain berbeda; bila subdomain
    // pertama bermasalah, cadangan kedua memakai subdomain berikutnya.
    final indeks = (x + y) % _subdomainCarto.length;
    final cadangan = <String>[
      for (var geser = 0; geser < 2; geser++)
        'https://${_subdomainCarto[(indeks + geser) % _subdomainCarto.length]}'
            '.basemaps.cartocdn.com/rastertiles/voyager/$z/$x/$y.png',
    ];

    return GambarTilePeta(
      urlUtama: urlUtama,
      urlCadangan: cadangan,
      headers: headers,
      klien: _klien,
      onBerhasil: onBerhasil,
      onGagal: onGagal,
    );
  }
}

/// [ImageProvider] tile yang mencoba URL utama lalu URL cadangan.
///
/// Berbeda dengan `MapNetworkImageProvider` bawaan flutter_map, kesamaan
/// objek ini ditentukan oleh [urlUtama] saja. Dengan begitu hasil yang berasal
/// dari URL cadangan tetap dapat di-cache dan tidak diunduh ulang saat widget
/// peta dibangun kembali.
@immutable
class GambarTilePeta extends ImageProvider<GambarTilePeta> {
  const GambarTilePeta({
    required this.urlUtama,
    required this.urlCadangan,
    required this.headers,
    required this.klien,
    this.onBerhasil,
    this.onGagal,
  });

  final String urlUtama;
  final List<String> urlCadangan;
  final Map<String, String> headers;
  final http.Client klien;
  final PanggilanTile? onBerhasil;
  final PanggilanTile? onGagal;

  @override
  Future<GambarTilePeta> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<GambarTilePeta>(this);

  @override
  ImageStreamCompleter loadImage(
    GambarTilePeta key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: _muat(decode),
    scale: 1,
    debugLabel: urlUtama,
    informationCollector: () => <DiagnosticsNode>[
      DiagnosticsProperty<String>('URL tile', urlUtama),
      DiagnosticsProperty<List<String>>('URL cadangan', urlCadangan),
    ],
  );

  Future<ui.Codec> _muat(ImageDecoderCallback decode) async {
    Uint8List? bytes;
    for (final url in <String>[urlUtama, ...urlCadangan]) {
      bytes = await _unduh(url);
      if (bytes != null) break;
    }

    if (bytes == null) {
      _laporGagal();
      throw Exception('Tile peta gagal dimuat: $urlUtama');
    }

    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final codec = await decode(buffer);
      onBerhasil?.call();
      return codec;
    } catch (_) {
      _laporGagal();
      rethrow;
    }
  }

  Future<Uint8List?> _unduh(String url) async {
    try {
      final respons = await klien
          .get(
            Uri.parse(url),
            headers: <String, String>{
              ...headers,
              'Accept': 'image/png,image/*;q=0.8',
            },
          )
          .timeout(batasWaktuTile);

      if (respons.statusCode != 200 || respons.bodyBytes.isEmpty) {
        debugPrint('[peta] HTTP ${respons.statusCode} dari $url');
        return null;
      }

      final tipe = (respons.headers['content-type'] ?? '').toLowerCase();
      if (!tipe.startsWith('image/')) {
        debugPrint('[peta] respons bukan gambar dari $url ($tipe)');
        return null;
      }

      return respons.bodyBytes;
    } catch (e) {
      debugPrint('[peta] tile gagal diunduh dari $url: $e');
      return null;
    }
  }

  void _laporGagal() {
    scheduleMicrotask(() {
      PaintingBinding.instance.imageCache.evict(this);
      onGagal?.call();
    });
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GambarTilePeta && urlUtama == other.urlUtama);

  @override
  int get hashCode => urlUtama.hashCode;
}
