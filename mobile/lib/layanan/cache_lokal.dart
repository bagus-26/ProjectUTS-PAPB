import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../konfigurasi/konfigurasi.dart';
import 'sesi_auth.dart';

/// Metadata ringkas produk yang disimpan di RAM & disk (`produk_index.json`)
/// agar Riwayat Pesanan, Detail Pesanan, dan Keranjang selalu mengetahui URL
/// foto menu dan kategorinya walaupun snapshot lama belum menyertakan URL.
class InfoGambarProduk {
  final int? produkId;
  final String nama;
  final String? gambarUrl;
  final String kategori;

  const InfoGambarProduk({
    this.produkId,
    required this.nama,
    this.gambarUrl,
    this.kategori = 'Makanan',
  });

  factory InfoGambarProduk.fromJson(Map<String, dynamic> json) {
    final idRaw = json['produk_id'];
    final id = idRaw is int
        ? idRaw
        : (idRaw is num
              ? idRaw.toInt()
              : int.tryParse(idRaw?.toString() ?? ''));
    final gambar = Konfigurasi.normalisasiUrlGambar(
      json['gambar_url']?.toString(),
    );
    final kat = json['kategori']?.toString().trim();
    return InfoGambarProduk(
      produkId: (id != null && id > 0) ? id : null,
      nama: json['nama']?.toString().trim() ?? '',
      gambarUrl: gambar,
      kategori: (kat == null || kat.isEmpty) ? 'Makanan' : kat,
    );
  }

  Map<String, dynamic> toJson() => {
    if (produkId != null) 'produk_id': produkId,
    'nama': nama,
    if (gambarUrl != null) 'gambar_url': gambarUrl,
    'kategori': kategori,
  };
}

/// Penyimpanan cache offline-first di disk permanen (`ApplicationSupportDirectory`)
/// dan RAM untuk JSON respons `GET`, indeks metadata produk, serta berkas biner
/// foto menu.
class CacheLokal {
  CacheLokal._();

  static const int _batasGambarMemori = 96;
  static const int _maksUnduhanParalel = 3;

  static Directory? _direktoriUji;
  static Directory? _direktoriDasar;
  static bool _sudahMuatIndeks = false;
  static Future<void>? _prosesInisialisasi;
  static bool _indeksKotor = false;
  static bool _autoPrefetchGambar = true;

  static final Map<String, Map<String, dynamic>> _memoriApi =
      <String, Map<String, dynamic>>{};
  static final Map<int, InfoGambarProduk> _indeksPerId =
      <int, InfoGambarProduk>{};
  static final Map<String, InfoGambarProduk> _indeksPerNama =
      <String, InfoGambarProduk>{};

  static final LinkedHashMap<String, Uint8List> _memoriGambar =
      LinkedHashMap<String, Uint8List>();
  static final Map<String, Future<Uint8List?>> _unduhanBerjalan =
      <String, Future<Uint8List?>>{};
  static final Queue<String> _antreanPrefetch = Queue<String>();
  static int _prefetchAktif = 0;

  static final Dio _klienGambar = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 12),
      followRedirects: true,
      validateStatus: (status) =>
          status != null && status >= 200 && status < 300,
    ),
  );

  /// Mengatur direktori khusus pengujian unit agar terisolasi dari direktori OS.
  @visibleForTesting
  static void aturDirektoriUji(
    Directory? direktori, {
    bool autoPrefetch = false,
  }) {
    _direktoriUji = direktori;
    _direktoriDasar = direktori;
    _autoPrefetchGambar = direktori == null ? true : autoPrefetch;
    _sudahMuatIndeks = false;
    _prosesInisialisasi = null;
    _indeksKotor = false;
    _memoriApi.clear();
    _indeksPerId.clear();
    _indeksPerNama.clear();
    _memoriGambar.clear();
    _unduhanBerjalan.clear();
    _antreanPrefetch.clear();
  }

  /// Memuat indeks metadata produk dari disk saat aplikasi mulai.
  static Future<void> inisialisasi() {
    if (_sudahMuatIndeks) return Future<void>.value();
    final aktif = _prosesInisialisasi;
    if (aktif != null) return aktif;

    final proses = _muatIndeksDariDisk();
    _prosesInisialisasi = proses;
    return proses;
  }

  static Future<Directory> _ambilDirektoriDasar() async {
    if (_direktoriUji != null) {
      if (!await _direktoriUji!.exists()) {
        await _direktoriUji!.create(recursive: true);
      }
      return _direktoriUji!;
    }
    if (_direktoriDasar != null) return _direktoriDasar!;

    try {
      final dir = await getApplicationSupportDirectory();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _direktoriDasar = dir;
      return dir;
    } catch (_) {
      final cadangan = Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}makanyuk_cache_support',
      );
      if (!await cadangan.exists()) {
        await cadangan.create(recursive: true);
      }
      _direktoriDasar = cadangan;
      return cadangan;
    }
  }

  static Future<Directory> _ambilDirektoriApi() async {
    final dasar = await _ambilDirektoriDasar();
    final dir = Directory(
      '${dasar.path}${Platform.pathSeparator}makanyuk_api_cache',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<Directory> _ambilDirektoriGambar() async {
    final dasar = await _ambilDirektoriDasar();
    final dir = Directory(
      '${dasar.path}${Platform.pathSeparator}makanyuk_img_cache',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static String normalisasiNamaProduk(String nama) =>
      nama.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  /// Hash heksadesimal deterministik tanpa paket kripto tambahan.
  static String _hashKunci(String masukan) {
    final bytes = utf8.encode(masukan);
    int h1 = 0x811c9dc5;
    int h2 = 0x9e3779b9;
    for (final b in bytes) {
      h1 ^= b;
      h1 = (h1 * 0x01000193) & 0xffffffff;
      h2 ^= (b + 0x3d) & 0xff;
      h2 = (h2 * 0x85ebca6b) & 0xffffffff;
    }
    final p1 = h1.toRadixString(16).padLeft(8, '0');
    final p2 = h2.toRadixString(16).padLeft(8, '0');
    return '$p1${p2}_${bytes.length}';
  }

  static String _normalisasiJalur(String jalur) {
    var bersih = jalur.trim();
    if (!bersih.startsWith('/')) bersih = '/$bersih';
    if (bersih.length > 1 && bersih.endsWith('/')) {
      bersih = bersih.substring(0, bersih.length - 1);
    }
    return bersih;
  }

  static String _kunciKanonik(String jalur, Map<String, dynamic>? query) {
    final jalurNormal = _normalisasiJalur(jalur);
    if (query == null || query.isEmpty) return jalurNormal;

    final entri = <MapEntry<String, String>>[];
    for (final item in query.entries) {
      if (item.value == null) continue;
      final nilai = item.value.toString().trim();
      if (nilai.isEmpty) continue;
      entri.add(MapEntry(item.key, nilai));
    }
    if (entri.isEmpty) return jalurNormal;

    entri.sort((a, b) => a.key.compareTo(b.key));
    final kueri = entri
        .map(
          (e) =>
              '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
        )
        .join('&');
    return '$jalurNormal?$kueri';
  }

  static bool _adalahJalurPublik(String jalurNormal) {
    return jalurNormal == '/produk' ||
        jalurNormal.startsWith('/produk/') ||
        jalurNormal == '/kategori' ||
        jalurNormal == '/toko' ||
        jalurNormal == '/metode-pembayaran';
  }

  static String _scopeUntukJalur(String jalurNormal) {
    if (_adalahJalurPublik(jalurNormal)) return 'publik';
    final idPengguna = SesiAuth.pengguna?.id;
    if (idPengguna != null && idPengguna > 0) {
      return 'user_$idPengguna';
    }
    final token = SesiAuth.token;
    if (token != null && token.isNotEmpty) {
      return 'tok_${_hashKunci(token)}';
    }
    return 'anon';
  }

  static Future<void> _tulisTeksAtomik(File berkas, String isi) async {
    final sementara = File(
      '${berkas.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await sementara.writeAsString(isi, flush: true);
      await sementara.rename(berkas.path);
    } catch (_) {
      try {
        if (await sementara.exists()) await sementara.delete();
      } catch (_) {}
      await berkas.writeAsString(isi, flush: true);
    }
  }

  static Future<void> _tulisBytesAtomik(File berkas, List<int> bytes) async {
    final sementara = File(
      '${berkas.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await sementara.writeAsBytes(bytes, flush: true);
      await sementara.rename(berkas.path);
    } catch (_) {
      try {
        if (await sementara.exists()) await sementara.delete();
      } catch (_) {}
      await berkas.writeAsBytes(bytes, flush: true);
    }
  }

  // -------------------------------------------------------------
  // 1. Persistent JSON Disk Cache untuk Endpoint GET
  // -------------------------------------------------------------

  static Future<void> simpanResponsGet(
    String jalur, {
    Map<String, dynamic>? query,
    required Map<String, dynamic> isi,
  }) async {
    await inisialisasi();
    final jalurNormal = _normalisasiJalur(jalur);
    final kanonik = _kunciKanonik(jalurNormal, query);
    final scope = _scopeUntukJalur(jalurNormal);
    final salinan = _salinPetaJson(isi);

    await _simpanEntriApi(scope: scope, kanonik: kanonik, isi: salinan);
    await _indeksDanTurunkanEntri(
      jalurNormal: jalurNormal,
      scope: scope,
      data: salinan['data'],
    );
  }

  /// Memperbarui cache detail pesanan tunggal (mis. seusai cek pembayaran / batal).
  static Future<void> simpanSnapshotPesanan(
    int pesananId,
    Map<String, dynamic> dataPesanan,
  ) async {
    if (pesananId <= 0) return;
    await inisialisasi();
    final jalurNormal = '/pesanan/$pesananId';
    final scope = _scopeUntukJalur(jalurNormal);
    await _simpanEntriApi(
      scope: scope,
      kanonik: jalurNormal,
      isi: <String, dynamic>{
        'status': 'success',
        'code': 200,
        'data': _salinPetaJson(dataPesanan),
      },
    );
    _indeksItemDariPesanan(dataPesanan);
    if (_indeksKotor) {
      await simpanIndeksProduk();
    }
  }

  static Future<void> _simpanEntriApi({
    required String scope,
    required String kanonik,
    required Map<String, dynamic> isi,
  }) async {
    final kunciMemori = '$scope::$kanonik';
    _memoriApi[kunciMemori] = isi;

    try {
      final dir = await _ambilDirektoriApi();
      final berkas = File(
        '${dir.path}${Platform.pathSeparator}api_${scope}_${_hashKunci(kanonik)}.json',
      );
      final bungkus = jsonEncode(<String, dynamic>{
        'kanonik': kanonik,
        'disimpan_pada': DateTime.now().toIso8601String(),
        'isi': isi,
      });
      await _tulisTeksAtomik(berkas, bungkus);
    } catch (_) {
      // Kegagalan I/O disk tidak boleh memutus alur utama aplikasi.
    }
  }

  static Future<Map<String, dynamic>?> ambilResponsGet(
    String jalur, {
    Map<String, dynamic>? query,
  }) async {
    await inisialisasi();
    final jalurNormal = _normalisasiJalur(jalur);
    final kanonik = _kunciKanonik(jalurNormal, query);
    final scope = _scopeUntukJalur(jalurNormal);
    final kunciMemori = '$scope::$kanonik';

    final dariMemori = _memoriApi[kunciMemori];
    if (dariMemori != null) {
      return _salinPetaJson(dariMemori);
    }

    try {
      final dir = await _ambilDirektoriApi();
      final berkas = File(
        '${dir.path}${Platform.pathSeparator}api_${scope}_${_hashKunci(kanonik)}.json',
      );
      if (!await berkas.exists()) return null;

      final mentah = await berkas.readAsString();
      final terurai = jsonDecode(mentah);
      if (terurai is Map && terurai['isi'] is Map) {
        final isi = Map<String, dynamic>.from(terurai['isi'] as Map);
        _memoriApi[kunciMemori] = isi;
        return _salinPetaJson(isi);
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  /// Menghapus cache data pribadi akun saat logout, tanpa menghapus foto menu
  /// publik maupun indeks foto produk.
  static Future<void> hapusCachePengguna() async {
    _memoriApi.removeWhere((kunci, _) => !kunci.startsWith('publik::'));
    try {
      final dir = await _ambilDirektoriApi();
      await for (final entitas in dir.list(followLinks: false)) {
        if (entitas is! File) continue;
        final nama = entitas.uri.pathSegments.isEmpty
            ? ''
            : entitas.uri.pathSegments.last;
        if (nama.startsWith('api_') && !nama.startsWith('api_publik_')) {
          try {
            await entitas.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  // -------------------------------------------------------------
  // 2. Product Image & Metadata Registry (RAM + Disk)
  // -------------------------------------------------------------

  static Future<void> _muatIndeksDariDisk() async {
    try {
      final dir = await _ambilDirektoriApi();
      final berkas = File(
        '${dir.path}${Platform.pathSeparator}produk_index.json',
      );
      if (await berkas.exists()) {
        final mentah = await berkas.readAsString();
        final terurai = jsonDecode(mentah);
        if (terurai is List) {
          for (final item in terurai) {
            if (item is! Map) continue;
            final info = InfoGambarProduk.fromJson(
              Map<String, dynamic>.from(item),
            );
            _masukkanKeIndeksMemori(info);
          }
        }
      }
    } catch (_) {
      // Abaikan berkas rusak; indeks akan dibangun ulang dari respons terbaru.
    } finally {
      _sudahMuatIndeks = true;
      _prosesInisialisasi = null;
    }
  }

  static void _masukkanKeIndeksMemori(InfoGambarProduk baru) {
    final kunciNama = normalisasiNamaProduk(baru.nama);
    final lamaId = (baru.produkId != null && baru.produkId! > 0)
        ? _indeksPerId[baru.produkId!]
        : null;
    final lamaNama = kunciNama.isNotEmpty ? _indeksPerNama[kunciNama] : null;
    final lama = lamaId ?? lamaNama;

    final gambarGabung = baru.gambarUrl ?? lama?.gambarUrl;
    final kategoriGabung =
        (baru.kategori.trim().isNotEmpty &&
            !(baru.kategori == 'Makanan' &&
                lama != null &&
                lama.kategori != 'Makanan'))
        ? baru.kategori.trim()
        : (lama?.kategori ?? 'Makanan');
    final idGabung = (baru.produkId != null && baru.produkId! > 0)
        ? baru.produkId
        : lama?.produkId;
    final namaGabung = baru.nama.trim().isNotEmpty
        ? baru.nama.trim()
        : (lama?.nama ?? '');

    if (namaGabung.isEmpty && idGabung == null) return;

    final hasil = InfoGambarProduk(
      produkId: idGabung,
      nama: namaGabung,
      gambarUrl: gambarGabung,
      kategori: kategoriGabung,
    );

    final berubah =
        lama == null ||
        lama.produkId != hasil.produkId ||
        lama.gambarUrl != hasil.gambarUrl ||
        lama.kategori != hasil.kategori ||
        lama.nama != hasil.nama;

    if (idGabung != null && idGabung > 0) {
      _indeksPerId[idGabung] = hasil;
    }
    final kunciHasil = normalisasiNamaProduk(namaGabung);
    if (kunciHasil.isNotEmpty) {
      _indeksPerNama[kunciHasil] = hasil;
    }
    if (berubah) {
      _indeksKotor = true;
    }
  }

  /// Mencatat metadata produk ke RAM secara sinkron (tanpa Timer).
  static void catatProdukMemori({
    int? produkId,
    required String nama,
    String? gambarUrl,
    String? kategori,
  }) {
    final bersihNama = nama.trim();
    final urlNormal = Konfigurasi.normalisasiUrlGambar(gambarUrl);
    if (bersihNama.isEmpty && (produkId == null || produkId <= 0)) return;
    if (urlNormal == null && (kategori == null || kategori.trim().isEmpty)) {
      return;
    }

    _masukkanKeIndeksMemori(
      InfoGambarProduk(
        produkId: (produkId != null && produkId > 0) ? produkId : null,
        nama: bersihNama,
        gambarUrl: urlNormal,
        kategori: (kategori == null || kategori.trim().isEmpty)
            ? 'Makanan'
            : kategori.trim(),
      ),
    );
  }

  /// Mencatat produk ke RAM sekaligus menyimpannya ke `produk_index.json`.
  static Future<void> daftarkanProduk({
    int? produkId,
    required String nama,
    String? gambarUrl,
    String? kategori,
  }) async {
    await inisialisasi();
    catatProdukMemori(
      produkId: produkId,
      nama: nama,
      gambarUrl: gambarUrl,
      kategori: kategori,
    );
    if (_indeksKotor) {
      await simpanIndeksProduk();
    }
  }

  /// Menyimpan indeks metadata produk ke `produk_index.json`.
  static Future<void> simpanIndeksProduk() async {
    if (!_indeksKotor) return;
    _indeksKotor = false;

    try {
      final unik = <String, InfoGambarProduk>{};
      for (final info in _indeksPerNama.values) {
        final k = '${info.produkId ?? 0}::${normalisasiNamaProduk(info.nama)}';
        unik[k] = info;
      }
      for (final info in _indeksPerId.values) {
        final k = '${info.produkId ?? 0}::${normalisasiNamaProduk(info.nama)}';
        unik[k] = info;
      }

      final daftarJson = unik.values.map((e) => e.toJson()).toList();
      final dir = await _ambilDirektoriApi();
      final berkas = File(
        '${dir.path}${Platform.pathSeparator}produk_index.json',
      );
      await _tulisTeksAtomik(berkas, jsonEncode(daftarJson));
    } catch (_) {
      _indeksKotor = true;
    }
  }

  /// Mencari metadata produk berdasarkan `produkId` atau `nama` menu.
  static InfoGambarProduk? cariInfoProduk({int? produkId, String? nama}) {
    InfoGambarProduk? dariId;
    if (produkId != null && produkId > 0) {
      dariId = _indeksPerId[produkId];
      if (dariId != null &&
          dariId.gambarUrl != null &&
          dariId.gambarUrl!.isNotEmpty) {
        return dariId;
      }
    }

    if (nama != null && nama.trim().isNotEmpty) {
      final dariNama = _indeksPerNama[normalisasiNamaProduk(nama)];
      if (dariNama != null) {
        if (dariNama.gambarUrl != null && dariNama.gambarUrl!.isNotEmpty) {
          return dariNama;
        }
        return dariId ?? dariNama;
      }
    }

    return dariId;
  }

  static Future<void> _indeksDanTurunkanEntri({
    required String jalurNormal,
    required String scope,
    required dynamic data,
  }) async {
    final urlUntukPrefetch = <String>{};

    void catatMapProduk(Map<dynamic, dynamic> item) {
      final id = _bacaInt(item['id'] ?? item['produk_id']);
      final nama =
          (item['nama'] ?? item['nama_produk'])?.toString().trim() ?? '';
      final produkSub = item['produk'] is Map
          ? item['produk'] as Map<dynamic, dynamic>
          : null;
      final gambar =
          (item['gambar_url'] ?? produkSub?['gambar_url'])?.toString();
      final kategori =
          (item['kategori'] ?? produkSub?['kategori'])?.toString();

      catatProdukMemori(
        produkId: id,
        nama: nama,
        gambarUrl: gambar,
        kategori: kategori,
      );
      final urlNormal = Konfigurasi.normalisasiUrlGambar(gambar);
      if (urlNormal != null) {
        urlUntukPrefetch.add(urlNormal);
      }
    }

    if ((jalurNormal == '/produk' || jalurNormal == '/favorit') &&
        data is List) {
      for (final elemen in data) {
        if (elemen is! Map) continue;
        catatMapProduk(elemen);
        if (jalurNormal == '/produk') {
          final id = _bacaInt(elemen['id']);
          if (id != null && id > 0) {
            await _simpanEntriApi(
              scope: 'publik',
              kanonik: '/produk/$id',
              isi: <String, dynamic>{
                'status': 'success',
                'code': 200,
                'data': Map<String, dynamic>.from(elemen),
              },
            );
          }
        }
      }
    } else if (jalurNormal.startsWith('/produk/') &&
        !jalurNormal.endsWith('/ulasan') &&
        data is Map) {
      catatMapProduk(data);
    } else if (jalurNormal == '/pesanan' && data is List) {
      for (final elemen in data) {
        if (elemen is! Map) continue;
        final petaPesanan = Map<String, dynamic>.from(elemen);
        _indeksItemDariPesanan(petaPesanan, urlUntukPrefetch: urlUntukPrefetch);

        final id = _bacaInt(petaPesanan['id']);
        if (id != null && id > 0) {
          final jalurDetail = '/pesanan/$id';
          final adaLama = await ambilResponsGet(jalurDetail);
          final itemsBaru = petaPesanan['items'] ?? petaPesanan['detail'];
          final itemsLama = (adaLama?['data'] is Map)
              ? ((adaLama!['data'] as Map)['items'] ??
                    (adaLama['data'] as Map)['detail'])
              : null;
          final bolehTimpa =
              adaLama == null ||
              (itemsBaru is List && itemsBaru.isNotEmpty) ||
              !(itemsLama is List && itemsLama.isNotEmpty);
          if (bolehTimpa) {
            await _simpanEntriApi(
              scope: scope,
              kanonik: jalurDetail,
              isi: <String, dynamic>{
                'status': 'success',
                'code': 200,
                'data': petaPesanan,
              },
            );
          }
        }
      }
    } else if (jalurNormal.startsWith('/pesanan/') &&
        !jalurNormal.endsWith('/tracking') &&
        data is Map) {
      _indeksItemDariPesanan(
        Map<String, dynamic>.from(data),
        urlUntukPrefetch: urlUntukPrefetch,
      );
    } else if (jalurNormal == '/keranjang' && data is Map) {
      final items = data['items'];
      if (items is List) {
        for (final item in items) {
          if (item is Map) catatMapProduk(item);
        }
      }
    }

    if (_indeksKotor) {
      await simpanIndeksProduk();
    }

    if (_autoPrefetchGambar && urlUntukPrefetch.isNotEmpty) {
      for (final url in urlUntukPrefetch) {
        _jadwalkanPrefetchGambar(url);
      }
    }
  }

  static void _indeksItemDariPesanan(
    Map<String, dynamic> petaPesanan, {
    Set<String>? urlUntukPrefetch,
  }) {
    final items = petaPesanan['items'] ?? petaPesanan['detail'];
    if (items is! List) return;
    for (final item in items) {
      if (item is! Map) continue;
      final produkSub = item['produk'] is Map
          ? item['produk'] as Map<dynamic, dynamic>
          : null;
      final id = _bacaInt(item['produk_id'] ?? produkSub?['id']);
      final nama =
          (item['nama_produk'] ?? item['nama'] ?? produkSub?['nama'])
              ?.toString()
              .trim() ??
          '';
      final gambar =
          (item['gambar_url'] ?? produkSub?['gambar_url'])?.toString();
      final kategori =
          (item['kategori'] ?? produkSub?['kategori'])?.toString();

      catatProdukMemori(
        produkId: id,
        nama: nama,
        gambarUrl: gambar,
        kategori: kategori,
      );
      final urlNormal = Konfigurasi.normalisasiUrlGambar(gambar);
      if (urlNormal != null) {
        urlUntukPrefetch?.add(urlNormal);
      }
    }
  }

  // -------------------------------------------------------------
  // 3. Persistent Binary Image Disk + RAM Cache
  // -------------------------------------------------------------

  static void _simpanGambarKeMemori(String urlNormal, Uint8List bytes) {
    if (bytes.isEmpty) return;
    _memoriGambar.remove(urlNormal);
    _memoriGambar[urlNormal] = bytes;
    while (_memoriGambar.length > _batasGambarMemori) {
      _memoriGambar.remove(_memoriGambar.keys.first);
    }
  }

  /// Mengambil bytes gambar secara sinkron dari RAM bila sudah dimuat.
  static Uint8List? ambilGambarMemori(String? rawUrl) {
    final urlNormal = Konfigurasi.normalisasiUrlGambar(rawUrl);
    if (urlNormal == null) return null;
    final ada = _memoriGambar.remove(urlNormal);
    if (ada != null) {
      // Perbarui urutan LRU
      _memoriGambar[urlNormal] = ada;
    }
    return ada;
  }

  /// Menyimpan bytes gambar langsung ke RAM dan disk.
  static Future<void> simpanGambarBytes(String rawUrl, Uint8List bytes) async {
    final urlNormal = Konfigurasi.normalisasiUrlGambar(rawUrl);
    if (urlNormal == null || bytes.isEmpty) return;

    _simpanGambarKeMemori(urlNormal, bytes);
    try {
      final dir = await _ambilDirektoriGambar();
      final berkas = File(
        '${dir.path}${Platform.pathSeparator}img_${_hashKunci(urlNormal)}.img',
      );
      await _tulisBytesAtomik(berkas, bytes);
    } catch (_) {}
  }

  /// Memuat gambar dari RAM -> Disk -> Jaringan (lalu menyimpannya ke disk).
  /// Mengembalikan `null` bila offline dan belum pernah ter-cache di disk.
  static Future<Uint8List?> muatAtauUnduhGambar(
    String? rawUrl, {
    Dio? klien,
  }) async {
    final urlNormal = Konfigurasi.normalisasiUrlGambar(rawUrl);
    if (urlNormal == null) return null;

    final dariMemori = ambilGambarMemori(urlNormal);
    if (dariMemori != null) return dariMemori;

    final berjalan = _unduhanBerjalan[urlNormal];
    if (berjalan != null) return berjalan;

    final tugas = _muatAtauUnduhInternal(urlNormal, klien: klien);
    _unduhanBerjalan[urlNormal] = tugas;
    try {
      return await tugas;
    } finally {
      if (identical(_unduhanBerjalan[urlNormal], tugas)) {
        _unduhanBerjalan.remove(urlNormal);
      }
    }
  }

  static Future<Uint8List?> _muatAtauUnduhInternal(
    String urlNormal, {
    Dio? klien,
  }) async {
    File? berkasDisk;
    try {
      final dir = await _ambilDirektoriGambar();
      berkasDisk = File(
        '${dir.path}${Platform.pathSeparator}img_${_hashKunci(urlNormal)}.img',
      );
      if (await berkasDisk.exists()) {
        final bytesDisk = await berkasDisk.readAsBytes();
        if (bytesDisk.isNotEmpty) {
          _simpanGambarKeMemori(urlNormal, bytesDisk);
          return bytesDisk;
        }
      }
    } catch (_) {}

    try {
      final respon = await (klien ?? _klienGambar).get<List<int>>(
        urlNormal,
        options: Options(responseType: ResponseType.bytes),
      );
      final data = respon.data;
      if (data == null || data.isEmpty) return null;

      final bytes = data is Uint8List ? data : Uint8List.fromList(data);
      _simpanGambarKeMemori(urlNormal, bytes);
      if (berkasDisk != null) {
        await _tulisBytesAtomik(berkasDisk, bytes);
      }
      return bytes;
    } catch (_) {
      return null;
    }
  }

  static void _jadwalkanPrefetchGambar(String urlNormal) {
    if (_memoriGambar.containsKey(urlNormal) ||
        _unduhanBerjalan.containsKey(urlNormal) ||
        _antreanPrefetch.contains(urlNormal)) {
      return;
    }
    _antreanPrefetch.add(urlNormal);
    _prosesAntreanPrefetch();
  }

  static void _prosesAntreanPrefetch() {
    while (_prefetchAktif < _maksUnduhanParalel &&
        _antreanPrefetch.isNotEmpty) {
      final url = _antreanPrefetch.removeFirst();
      _prefetchAktif++;
      unawaited(
        muatAtauUnduhGambar(url).whenComplete(() {
          _prefetchAktif--;
          _prosesAntreanPrefetch();
        }),
      );
    }
  }

  static int? _bacaInt(dynamic nilai) {
    if (nilai is int) return nilai;
    if (nilai is num) return nilai.toInt();
    return int.tryParse(nilai?.toString() ?? '');
  }

  static Map<String, dynamic> _salinPetaJson(Map<String, dynamic> sumber) {
    return jsonDecode(jsonEncode(sumber)) as Map<String, dynamic>;
  }
}
