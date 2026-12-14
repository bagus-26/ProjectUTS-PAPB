import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../konfigurasi/konfigurasi.dart';
import '../model/isi_keranjang.dart';
import '../model/item_keranjang.dart';
import '../model/katalog_promo.dart';
import '../model/kurir.dart';
import '../model/metode_pembayaran.dart';
import '../model/notifikasi.dart';
import '../model/pembayaran.dart';
import '../model/pengguna.dart';
import '../model/pesanan.dart';
import '../model/pesan_dukungan.dart';
import '../model/produk.dart';
import '../model/profil_pelanggan.dart';
import 'galat_api.dart';
import 'sesi_auth.dart';

/// Satu-satunya kelas yang melakukan pemanggilan HTTP (PRD Bagian 7.5).
///
/// Setiap permintaan melewati [_kirim] yang menerapkan:
/// * batas waktu 10 detik + `Authorization: Bearer` (token diatur di satu tempat),
/// * pembungkus respons seragam `status/code/message/data/errors`,
/// * exception bertipe sesuai matriks penanganan galat PRD Bagian 7.3.
class LayananApi {
  LayananApi();

  /// Satu klien Dio untuk semua endpoint; token dibaca ulang tiap request.
  static final Dio _klien =
      Dio(
          BaseOptions(
            baseUrl: Konfigurasi.baseUrl,
            connectTimeout: Konfigurasi.batasWaktu,
            receiveTimeout: Konfigurasi.batasWaktu,
            sendTimeout: Konfigurasi.batasWaktu,
            // Status non-2xx tetap diproses _prosesRespons agar pesan server dipakai.
            validateStatus: (_) => true,
          ),
        )
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (opsi, penangan) {
              final token = SesiAuth.token;
              if (token != null && token.isNotEmpty) {
                opsi.headers['Authorization'] = 'Bearer $token';
              }
              penangan.next(opsi);
            },
          ),
        );

  Map<String, String> _header({
    bool membawaBody = false,
    String? kunciIdempoten,
  }) {
    return {
      'Accept': 'application/json',
      if (membawaBody) 'Content-Type': 'application/json',
      if (kunciIdempoten != null && kunciIdempoten.isNotEmpty)
        'X-Kunci-Idempoten': kunciIdempoten,
    };
  }

  /// Jalur pengiriman tunggal untuk seluruh endpoint.
  Future<dynamic> kirim(
    String metode,
    String jalur, {
    Map<String, dynamic>? query,
    Object? body,
    String? kunciIdempoten,
  }) async {
    final header = _header(
      // Multipart menetapkan Content-Type sendiri, termasuk boundary.
      membawaBody: body != null && body is! FormData,
      kunciIdempoten: kunciIdempoten,
    );

    try {
      final respons = await _klien.request<dynamic>(
        jalur.startsWith('/') ? jalur : '/$jalur',
        data: body,
        queryParameters: query,
        options: Options(method: metode, headers: header),
      );

      return _prosesRespons(respons);
    } on DioException catch (galat) {
      if (galat.type == DioExceptionType.connectionTimeout ||
          galat.type == DioExceptionType.receiveTimeout ||
          galat.type == DioExceptionType.sendTimeout) {
        throw GalatApi.batasWaktu();
      }

      if (galat.type == DioExceptionType.connectionError ||
          galat.error is SocketException) {
        throw GalatApi.tidakAdaSambungan();
      }

      throw GalatApi.umum();
    } on GalatApi {
      rethrow;
    } catch (_) {
      throw GalatApi.umum();
    }
  }

  /// Membaca pembungkus respons dan melempar exception bertipe (PRD Bagian 6.2).
  dynamic _prosesRespons(Response<dynamic> respons) {
    Map<String, dynamic> isi = {};
    final data = respons.data;

    if (data is Map) {
      isi = Map<String, dynamic>.from(data);
    } else if (data is String) {
      try {
        final hasil = jsonDecode(data);
        if (hasil is Map<String, dynamic>) {
          isi = hasil;
        }
      } catch (_) {
        // Bukan JSON sah; penentuan galat tetap memakai kode status.
      }
    }

    final kode = respons.statusCode ?? 0;
    final pesan = isi['message']?.toString();

    if (kode == 200 || kode == 201) {
      return isi['data'];
    }

    if (kode == 401) {
      throw GalatApi.aksesDitolak(pesan);
    }

    if (kode == 404) {
      throw GalatApi.tidakDitemukan(pesan);
    }

    if (kode == 409) {
      final data = isi['data'];
      throw GalatApi.bentrok(
        pesan ?? 'Permintaan bertentangan dengan keadaan server.',
        data: data is Map ? Map<String, dynamic>.from(data) : null,
      );
    }

    if (kode == 422) {
      final rincian = <String, List<String>>{};
      final errors = isi['errors'];
      if (errors is Map) {
        errors.forEach((kunci, nilai) {
          rincian[kunci.toString()] = nilai is List
              ? nilai.map((item) => item.toString()).toList()
              : [nilai.toString()];
        });
      }

      throw GalatApi.validasi(
        pesan: pesan ?? 'Data yang dikirim tidak lengkap.',
        errors: rincian,
      );
    }

    if (kode >= 500) {
      throw GalatApi.galatServer();
    }

    throw GalatApi.umum(pesan);
  }

  List<Map<String, dynamic>> _daftar(dynamic data) {
    if (data is! List) return [];

    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Map<String, dynamic> _peta(dynamic data) {
    if (data is! Map) return <String, dynamic>{};

    return Map<String, dynamic>.from(data);
  }

  // -------------------------------------------------------------
  // Autentikasi Pelanggan (Email/Password & Google)
  // -------------------------------------------------------------

  ({String token, Pengguna pengguna}) _ekstrakHasilAuth(dynamic data) {
    if (data is! Map || data['pengguna'] is! Map) {
      throw GalatApi.umum('Respons login tidak valid.');
    }

    final pengguna = Map<String, dynamic>.from(data['pengguna'] as Map);
    return (
      token: data['token']?.toString() ?? '',
      pengguna: Pengguna.fromJson(pengguna),
    );
  }

  /// `POST /api/auth/register` — daftar akun pelanggan baru.
  Future<({String token, Pengguna pengguna})> daftarAkun({
    required String nama,
    required String email,
    required String phone,
    required String password,
  }) async {
    final data = await kirim(
      'POST',
      '/auth/register',
      body: {
        'nama': nama.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        'password': password,
      },
    );

    return _ekstrakHasilAuth(data);
  }

  /// `POST /api/auth/login` — masuk dengan username/email dan password.
  Future<({String token, Pengguna pengguna})> masukDenganKredensial({
    required String identitas,
    required String password,
  }) async {
    final data = await kirim(
      'POST',
      '/auth/login',
      body: {'identitas': identitas.trim(), 'password': password},
    );

    return _ekstrakHasilAuth(data);
  }

  /// `POST /api/auth/google` — verifikasi ID token Google di server.
  /// Login pertama otomatis membuat akun pelanggan.
  Future<({String token, Pengguna pengguna})> masukDenganGoogle(
    String idToken,
  ) async {
    final data = await kirim(
      'POST',
      '/auth/google',
      body: {'id_token': idToken},
    );

    return _ekstrakHasilAuth(data);
  }

  /// `GET /api/auth/me` — memastikan token masih berlaku.
  Future<Pengguna> ambilProfilAkun() async {
    final data = await kirim('GET', '/auth/me');
    if (data is! Map) {
      throw GalatApi.umum('Profil akun tidak valid.');
    }

    return Pengguna.fromJson(Map<String, dynamic>.from(data));
  }

  /// `POST /api/auth/logout` — mencabut token di server.
  Future<void> keluarAkun() async {
    await kirim('POST', '/auth/logout');
  }

  // -------------------------------------------------------------
  // Produk (A1)
  // -------------------------------------------------------------

  /// `GET /api/produk?kategori=&cari=` — kosong tetap 200 dengan `data: []`.
  Future<List<Produk>> ambilDaftarProduk({
    String? kategori,
    String? cari,
  }) async {
    final data = await kirim(
      'GET',
      '/produk',
      query: {
        if (kategori != null && kategori.isNotEmpty && kategori != 'Semua')
          'kategori': kategori,
        if (cari != null && cari.trim().isNotEmpty) 'cari': cari.trim(),
      },
    );

    return _daftar(data).map(Produk.fromJson).toList();
  }

  /// `GET /api/produk/{id}` — 404 → `GalatTidakDitemukan`.
  Future<Produk> ambilRincianProduk(int id) async {
    final data = await kirim('GET', '/produk/$id');
    if (data is! Map) {
      throw GalatApi.tidakDitemukan();
    }

    return Produk.fromJson(Map<String, dynamic>.from(data));
  }

  /// `GET /api/kategori` — daftar kategori untuk chip filter.
  Future<List<String>> ambilKategori() async {
    final data = await kirim('GET', '/kategori');

    return _daftar(data)
        .map((item) => (item['nama'] ?? item['kategori'])?.toString() ?? '')
        .where((nama) => nama.isNotEmpty)
        .toList();
  }

  // -------------------------------------------------------------
  // Keranjang (A2)
  // -------------------------------------------------------------

  /// `GET /api/keranjang?kurir_id=` — items + jumlah_item + ringkasan.
  /// `tujuan` (kota/kecamatan) membuat server menghitung ongkir RajaOngkir.
  Future<IsiKeranjang> ambilKeranjang({int? kurirId, String? tujuan}) async {
    final query = <String, dynamic>{};
    if (kurirId != null) query['kurir_id'] = kurirId;
    final tujuanBersih = tujuan?.trim();
    if (tujuanBersih != null && tujuanBersih.isNotEmpty) {
      query['tujuan'] = tujuanBersih;
    }
    final data = await kirim(
      'GET',
      '/keranjang',
      query: query.isEmpty ? null : query,
    );

    return IsiKeranjang.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  /// `POST /api/keranjang` — 201 (baris baru maupun hasil penggabungan, D-07).
  /// 409 bila stok kurang atau produk tidak tersedia.
  Future<ItemKeranjang> tambahKeKeranjang({
    required int produkId,
    required int jumlah,
    int? varianId,
    String? tingkatPedas,
    String? catatan,
  }) async {
    final data = await kirim(
      'POST',
      '/keranjang',
      body: {
        'produk_id': produkId,
        'jumlah': jumlah,
        'varian_id': ?varianId,
        'tingkat_pedas': ?tingkatPedas,
        if (catatan != null && catatan.isNotEmpty) 'catatan': catatan,
      },
    );

    return ItemKeranjang.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  /// `PUT /api/keranjang/{id}` — 422 bila jumlah ≤ 0, 409 bila stok kurang.
  Future<ItemKeranjang> ubahJumlahKeranjang({
    required int id,
    required int jumlah,
  }) async {
    final data = await kirim('PUT', '/keranjang/$id', body: {'jumlah': jumlah});

    return ItemKeranjang.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  /// `DELETE /api/keranjang/{id}` — 404 bila item sudah tidak ada.
  Future<void> hapusItemKeranjang(int id) async {
    await kirim('DELETE', '/keranjang/$id');
  }

  // -------------------------------------------------------------
  // Referensi (A3)
  // -------------------------------------------------------------

  /// `GET /api/kurir` — kurir internal beserta tarifnya.
  Future<List<Kurir>> ambilKurir() async {
    final data = await kirim('GET', '/kurir');

    return _daftar(data).map(Kurir.fromJson).toList();
  }

  /// `GET /api/metode-pembayaran` — metode pembayaran aktif.
  Future<List<MetodePembayaran>> ambilMetodePembayaran() async {
    final data = await kirim('GET', '/metode-pembayaran');

    return _daftar(data).map(MetodePembayaran.fromJson).toList();
  }

  // -------------------------------------------------------------
  // Checkout (A2)
  // -------------------------------------------------------------

  /// `POST /api/checkout` dengan header `X-Kunci-Idempoten` (PRD Bagian 7.4).
  ///
  /// 201 → pesanan baru; 409 → toko tutup / stok kurang / keranjang kosong;
  /// 422 → validasi per kolom.
  Future<Pesanan> buatCheckout({
    required String namaPenerima,
    required String alamatPenerima,
    required int kurirId,
    required String metodePembayaran,
    required String kunciIdempoten,
    String? phone,
    String? region,
    String? streetAddress,
    String? detailNote,
    String? label,
    double? latitude,
    double? longitude,
    int? voucherId,
  }) async {
    final data = await kirim(
      'POST',
      '/checkout',
      kunciIdempoten: kunciIdempoten,
      body: {
        'nama_penerima': namaPenerima,
        'alamat_penerima': alamatPenerima,
        'kurir_id': kurirId,
        'metode_pembayaran': metodePembayaran,
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        if (region != null && region.trim().isNotEmpty) 'region': region.trim(),
        if (streetAddress != null && streetAddress.trim().isNotEmpty)
          'street_address': streetAddress.trim(),
        if (detailNote != null && detailNote.trim().isNotEmpty)
          'detail_note': detailNote.trim(),
        if (label != null && label.trim().isNotEmpty) 'label': label.trim(),
        'latitude': ?latitude,
        'longitude': ?longitude,
        'user_voucher_id': ?voucherId,
      },
    );

    return Pesanan.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  // -------------------------------------------------------------
  // Pesanan (A3)
  // -------------------------------------------------------------

  /// `GET /api/pesanan` — riwayat, terbaru dahulu (diatur server).
  Future<List<Pesanan>> ambilDaftarPesanan() async {
    final data = await kirim('GET', '/pesanan');

    return _daftar(data).map(Pesanan.fromJson).toList();
  }

  /// `GET /api/pesanan/{id}` — rincian + item dengan harga saat beli.
  Future<Pesanan> ambilRincianPesanan(int id) async {
    final data = await kirim('GET', '/pesanan/$id');
    if (data is! Map) {
      throw GalatApi.tidakDitemukan();
    }

    return Pesanan.fromJson(Map<String, dynamic>.from(data));
  }

  /// `PATCH /api/pesanan/{id}/status` — hanya transisi sah (PRD Bagian 6.7).
  /// 409 bila transisi tidak sah, 422 bila nilai status tidak dikenal.
  Future<Pesanan> ubahStatusPesanan({
    required int id,
    required String status,
  }) async {
    final data = await kirim(
      'PATCH',
      '/pesanan/$id/status',
      body: {'status': status},
    );

    return Pesanan.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  // -------------------------------------------------------------
  // Pembayaran Xendit
  // -------------------------------------------------------------

  /// `POST /api/pesanan/{id}/pembayaran` — membuat atau memakai ulang
  /// tautan pembayaran Xendit untuk pesanan yang masih menunggu pembayaran.
  Future<Pembayaran> buatPembayaran(int id) async {
    final data = await kirim('POST', '/pesanan/$id/pembayaran');

    if (data is! Map) {
      throw GalatApi.umum('Halaman pembayaran belum tersedia.');
    }

    return Pembayaran.fromJson(Map<String, dynamic>.from(data));
  }

  // -------------------------------------------------------------
  // Profil pelanggan
  // -------------------------------------------------------------

  /// `GET /api/profil` — identitas, poin, voucher, dan penghitung pesan.
  Future<ProfilPelanggan> ambilProfil() async {
    final data = await kirim('GET', '/profil');

    return ProfilPelanggan.fromJson(_peta(data));
  }

  /// `PATCH /api/profil` — memperbarui nama, nomor WhatsApp, dan email.
  Future<ProfilPelanggan> ubahProfil({
    required String nama,
    String? phone,
    String? email,
  }) async {
    final data = await kirim(
      'PATCH',
      '/profil',
      body: {
        'nama': nama.trim(),
        'phone': phone?.trim() ?? '',
        'email': email?.trim() ?? '',
      },
    );

    return ProfilPelanggan.fromJson(_peta(data));
  }

  /// `POST /api/profil/avatar` — unggah foto profil (multipart).
  Future<ProfilPelanggan> unggahAvatar(String path) async {
    final data = await kirim(
      'POST',
      '/profil/avatar',
      body: FormData.fromMap({
        'avatar': await MultipartFile.fromFile(
          path,
          filename: path.split(Platform.pathSeparator).last,
        ),
      }),
    );

    return ProfilPelanggan.fromJson(_peta(data));
  }

  // -------------------------------------------------------------
  // Promo & voucher
  // -------------------------------------------------------------

  /// `GET /api/promos` — saldo poin, katalog promo, dan voucher pelanggan.
  Future<KatalogPromo> ambilKatalogPromo() async {
    final data = await kirim('GET', '/promos');

    return KatalogPromo.fromJson(_peta(data));
  }

  /// `POST /api/promos/redeem-code` — klaim kode promo.
  Future<HasilTukarPromo> klaimKodePromo(String kode) async {
    final data = await kirim(
      'POST',
      '/promos/redeem-code',
      body: {'code': kode.trim()},
    );

    return HasilTukarPromo.fromJson(_peta(data));
  }

  /// `POST /api/promos/redeem-point` — tukar poin menjadi voucher.
  Future<HasilTukarPromo> tukarPoinPromo(int promoId) async {
    final data = await kirim(
      'POST',
      '/promos/redeem-point',
      body: {'promo_id': promoId},
    );

    return HasilTukarPromo.fromJson(_peta(data));
  }

  // -------------------------------------------------------------
  // Pusat bantuan (CS chat)
  // -------------------------------------------------------------

  /// `GET /api/support/messages` — percakapan pelanggan dengan CS.
  Future<List<PesanDukungan>> ambilPesanDukungan() async {
    final data = await kirim('GET', '/support/messages');

    return _daftar(data).map(PesanDukungan.fromJson).toList();
  }

  /// `POST /api/support/messages` — mengirim pesan ke CS.
  Future<PesanDukungan> kirimPesanDukungan(String pesan) async {
    final data = await kirim(
      'POST',
      '/support/messages',
      body: {'message': pesan.trim()},
    );

    return PesanDukungan.fromJson(_peta(data));
  }

  /// `GET /api/support/unread-count` — jumlah balasan CS yang belum dibaca.
  Future<int> ambilJumlahPesanBelumDibaca() async {
    final data = await kirim('GET', '/support/unread-count');
    final peta = _peta(data);

    return peta['jumlah'] is int
        ? peta['jumlah'] as int
        : int.tryParse(peta['jumlah']?.toString() ?? '') ?? 0;
  }

  // -------------------------------------------------------------
  // Notifikasi lonceng
  // -------------------------------------------------------------

  /// `GET /api/notifications` — daftar notifikasi terbaru + jumlah belum dibaca.
  Future<DaftarNotifikasi> ambilNotifikasi() async {
    final data = await kirim('GET', '/notifications');

    return DaftarNotifikasi.fromJson(_peta(data));
  }

  /// `POST /api/notifications/read` - menandai semua notifikasi terbaca.
  Future<void> tandaiNotifikasiTerbaca() async {
    await kirim('POST', '/notifications/read');
  }

  /// `POST /api/device-tokens` - mendaftarkan token FCM perangkat ini.
  Future<void> simpanTokenPerangkat(String token) async {
    await kirim(
      'POST',
      '/device-tokens',
      body: {
        'token': token,
        'platform': defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android',
      },
    );
  }

  /// `DELETE /api/device-tokens` - berhenti mengirim push ke perangkat ini.
  Future<void> hapusTokenPerangkat(String token) async {
    await kirim('DELETE', '/device-tokens', body: {'token': token});
  }

  // -------------------------------------------------------------
  // Permintaan generik (dipakai halaman pendukung)
  // -------------------------------------------------------------

  Future<dynamic> ambil(String jalur) => kirim('GET', jalur);
}
