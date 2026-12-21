import 'detail_pesanan.dart';
import 'pembayaran.dart';
import 'voucher_pelanggan.dart';

/// Status pesanan sesuai state machine PRD Bagian 6.7.
const Set<String> statusSah = {
  'menunggu_pembayaran',
  'menunggu_konfirmasi',
  'dibayar',
  'diproses',
  'dikirim',
  'selesai',
  'dibatalkan',
};

/// Model pesanan sesuai tabel `pesanan` (PRD Bagian 5) dan
/// `GET /api/pesanan/{id}` (PRD Bagian 6.3).
class Pesanan {
  final int id;
  final String nomorPesanan;
  final String status;
  final String namaPenerima;
  final String alamatPenerima;
  final String? phone;
  final String? region;
  final String? streetAddress;
  final String? detailNote;
  final String? label;
  final double? latitude;
  final double? longitude;
  final int subtotal;
  final int? ongkosKirim;
  final int diskon;
  final int total;
  final int poinDiberikan;
  final int? kurirId;
  final String? namaKurir;
  final String? wilayahKurir;
  final String? kurirNamaPetugas;
  final String? kurirTelepon;
  final double? kurirLatitude;
  final double? kurirLongitude;
  final double? tokoLatitude;
  final double? tokoLongitude;
  final double? jarakTokoKeTujuanKm;
  final double? jarakKurirKeTujuanKm;
  final int? estimasiTibaMenit;
  final String? alasanPembatalan;
  final String? catatanAdminPembatalan;
  final String? dibatalkanOleh;
  final String? dibatalkanPada;
  final String? dibayarPada;
  final String? permintaanBatalStatus;
  final String? permintaanBatalAlasan;
  final String? permintaanBatalRekening;
  final String? permintaanBatalPada;
  final String? permintaanBatalCatatanAdmin;
  final bool perluRefund;
  final String? refundStatus;
  final int? refundJumlah;
  final String? refundMetode;
  final String? refundReferensi;
  final String? refundRekeningTujuan;
  final String? refundCatatan;
  final String? refundedAt;
  final String kodeMetode;
  final String? namaMetode;
  final String? dibuatPada;
  final String? dikirimAt;
  final String? selesaiAt;
  final Pembayaran? pembayaran;
  final String? peringatanPembayaran;
  final VoucherPelanggan? voucher;
  final List<DetailPesanan> items;

  const Pesanan({
    required this.id,
    required this.nomorPesanan,
    required this.status,
    required this.namaPenerima,
    required this.alamatPenerima,
    this.phone,
    this.region,
    this.streetAddress,
    this.detailNote,
    this.label,
    this.latitude,
    this.longitude,
    required this.subtotal,
    this.ongkosKirim,
    this.diskon = 0,
    required this.total,
    this.poinDiberikan = 0,
    this.kurirId,
    this.namaKurir,
    this.wilayahKurir,
    this.kurirNamaPetugas,
    this.kurirTelepon,
    this.kurirLatitude,
    this.kurirLongitude,
    this.tokoLatitude,
    this.tokoLongitude,
    this.jarakTokoKeTujuanKm,
    this.jarakKurirKeTujuanKm,
    this.estimasiTibaMenit,
    this.alasanPembatalan,
    this.catatanAdminPembatalan,
    this.dibatalkanOleh,
    this.dibatalkanPada,
    this.dibayarPada,
    this.permintaanBatalStatus,
    this.permintaanBatalAlasan,
    this.permintaanBatalRekening,
    this.permintaanBatalPada,
    this.permintaanBatalCatatanAdmin,
    this.perluRefund = false,
    this.refundStatus,
    this.refundJumlah,
    this.refundMetode,
    this.refundReferensi,
    this.refundRekeningTujuan,
    this.refundCatatan,
    this.refundedAt,
    this.kodeMetode = '',
    this.namaMetode,
    this.dibuatPada,
    this.dikirimAt,
    this.selesaiAt,
    this.pembayaran,
    this.peringatanPembayaran,
    this.voucher,
    this.items = const [],
  });

  /// Label status untuk tampilan, mis. `menunggu_pembayaran` → `Menunggu Pembayaran`.
  String get labelStatus {
    final kata = status.replaceAll('_', ' ');
    if (kata.isEmpty) return status;

    return kata[0].toUpperCase() + kata.substring(1);
  }

  /// Alamat lengkap: jalan, wilayah, dan patokan bila tersedia.
  String get alamatLengkap {
    final bagian = <String>[
      (streetAddress ?? '').trim(),
      (region ?? '').trim(),
      (detailNote ?? '').trim(),
    ].where((teks) => teks.isNotEmpty).toList();

    if (bagian.isEmpty) return alamatPenerima;

    return bagian.join(', ');
  }

  String get labelAlamat =>
      (label == null || label!.trim().isEmpty) ? 'Alamat' : label!.trim();

  bool get punyaKoordinat => latitude != null && longitude != null;

  bool get sudahPernahDibayar =>
      (dibayarPada != null && dibayarPada!.trim().isNotEmpty) ||
      (pembayaran?.sudahDibayar ?? false) ||
      perluRefund ||
      (refundStatus != null && refundStatus!.isNotEmpty) ||
      const {
        'menunggu_konfirmasi',
        'dibayar',
        'diproses',
        'dikirim',
        'selesai',
      }.contains(status);

  /// Transisi sah berikutnya menurut PRD Bagian 6.7 (untuk tombol pembayaran).
  String? get statusBerikutnya => switch (status) {
    'menunggu_pembayaran' => 'menunggu_konfirmasi',
    'menunggu_konfirmasi' => 'dibayar',
    'dibayar' => 'diproses',
    'diproses' => 'dikirim',
    'dikirim' => 'selesai',
    _ => null,
  };

  bool get dapatDibayar => status == 'menunggu_pembayaran';

  factory Pesanan.fromJson(Map<String, dynamic> json) {
    final itemsRaw = json['items'] ?? json['detail'];
    final items = itemsRaw is List
        ? itemsRaw
              .whereType<Map>()
              .map(
                (item) =>
                    DetailPesanan.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
        : <DetailPesanan>[];

    final kurirRaw = json['kurir'];
    final kurirMap = kurirRaw is Map
        ? Map<String, dynamic>.from(kurirRaw)
        : <String, dynamic>{};

    final metodeRaw = json['metode_pembayaran'];
    final metodeMap = metodeRaw is Map
        ? Map<String, dynamic>.from(metodeRaw)
        : <String, dynamic>{};

    final pembayaranRaw = json['pembayaran'];
    final pembayaran = pembayaranRaw is Map
        ? Pembayaran.fromJson(Map<String, dynamic>.from(pembayaranRaw))
        : null;

    final voucherRaw = json['voucher'];
    final voucher = voucherRaw is Map
        ? VoucherPelanggan.fromJson(Map<String, dynamic>.from(voucherRaw))
        : null;

    final batalRaw = json['permintaan_batal'];
    final batalMap = batalRaw is Map
        ? Map<String, dynamic>.from(batalRaw)
        : <String, dynamic>{};

    final refundRaw = json['refund'];
    final refundMap = refundRaw is Map
        ? Map<String, dynamic>.from(refundRaw)
        : <String, dynamic>{};

    return Pesanan(
      id: _bilangan(json['id']),
      nomorPesanan: json['nomor_pesanan']?.toString() ?? '',
      status: json['status']?.toString() ?? 'menunggu_pembayaran',
      namaPenerima: json['nama_penerima']?.toString() ?? '',
      alamatPenerima: json['alamat_penerima']?.toString() ?? '',
      phone: json['phone']?.toString(),
      region: json['region']?.toString(),
      streetAddress: json['street_address']?.toString(),
      detailNote: json['detail_note']?.toString(),
      label: json['label']?.toString(),
      latitude: _pecahan(json['latitude']),
      longitude: _pecahan(json['longitude']),
      subtotal: _bilangan(json['subtotal']),
      ongkosKirim: json['ongkos_kirim'] == null
          ? null
          : _bilangan(json['ongkos_kirim']),
      diskon: _bilangan(json['discount_amount']),
      total: _bilangan(json['total']),
      poinDiberikan: _bilangan(json['poin_diberikan']),
      kurirId: json['kurir_id'] == null
          ? (kurirMap['id'] == null ? null : _bilangan(kurirMap['id']))
          : _bilangan(json['kurir_id']),
      namaKurir:
          kurirMap['nama']?.toString() ?? json['nama_kurir']?.toString(),
      wilayahKurir: kurirMap['wilayah']?.toString(),
      kurirNamaPetugas: json['kurir_nama_petugas']?.toString(),
      kurirTelepon: json['kurir_telepon']?.toString(),
      kurirLatitude: _pecahan(json['kurir_latitude']),
      kurirLongitude: _pecahan(json['kurir_longitude']),
      tokoLatitude:
          _pecahan(json['toko_latitude']) ??
          _pecahan(kurirMap['patokan_latitude']),
      tokoLongitude:
          _pecahan(json['toko_longitude']) ??
          _pecahan(kurirMap['patokan_longitude']),
      jarakTokoKeTujuanKm: _pecahan(json['jarak_toko_ke_tujuan_km']),
      jarakKurirKeTujuanKm: _pecahan(json['jarak_kurir_ke_tujuan_km']),
      estimasiTibaMenit: json['estimasi_tiba_menit'] == null
          ? null
          : _bilangan(json['estimasi_tiba_menit']),
      alasanPembatalan: json['alasan_pembatalan']?.toString(),
      catatanAdminPembatalan: json['catatan_admin_pembatalan']?.toString(),
      dibatalkanOleh: json['dibatalkan_oleh']?.toString(),
      dibatalkanPada: json['dibatalkan_pada']?.toString(),
      dibayarPada: json['dibayar_pada']?.toString(),
      permintaanBatalStatus:
          batalMap['status']?.toString() ??
          json['permintaan_batal_status']?.toString(),
      permintaanBatalAlasan:
          batalMap['alasan']?.toString() ??
          json['permintaan_batal_alasan']?.toString(),
      permintaanBatalRekening:
          batalMap['rekening_tujuan']?.toString() ??
          json['permintaan_batal_rekening']?.toString(),
      permintaanBatalPada:
          batalMap['diminta_pada']?.toString() ??
          json['permintaan_batal_pada']?.toString(),
      permintaanBatalCatatanAdmin:
          batalMap['catatan_admin']?.toString() ??
          json['permintaan_batal_catatan_admin']?.toString(),
      perluRefund:
          refundMap['perlu_refund'] == true || json['perlu_refund'] == true,
      refundStatus:
          refundMap['status']?.toString() ?? json['refund_status']?.toString(),
      refundJumlah: refundMap['jumlah'] != null
          ? _bilangan(refundMap['jumlah'])
          : (json['refund_amount'] != null
                ? _bilangan(json['refund_amount'])
                : null),
      refundMetode:
          refundMap['metode']?.toString() ?? json['refund_method']?.toString(),
      refundReferensi:
          refundMap['referensi']?.toString() ??
          json['xendit_refund_id']?.toString(),
      refundRekeningTujuan:
          refundMap['rekening_tujuan']?.toString() ??
          json['refund_rekening_tujuan']?.toString(),
      refundCatatan:
          refundMap['catatan']?.toString() ??
          json['refund_catatan_admin']?.toString(),
      refundedAt:
          refundMap['dikembalikan_pada']?.toString() ??
          json['refunded_at']?.toString(),
      kodeMetode: metodeRaw is String
          ? metodeRaw
          : (metodeMap['kode']?.toString() ??
                json['kode_metode']?.toString() ??
                ''),
      namaMetode:
          metodeMap['nama']?.toString() ?? json['nama_metode']?.toString(),
      dibuatPada:
          json['created_at']?.toString() ??
          json['dibuat_pada']?.toString() ??
          json['tanggal']?.toString(),
      dikirimAt: json['dikirim_at']?.toString(),
      selesaiAt: json['selesai_at']?.toString(),
      pembayaran: pembayaran,
      peringatanPembayaran: json['peringatan_pembayaran']?.toString(),
      voucher: voucher,
      items: items,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nomor_pesanan': nomorPesanan,
    'status': status,
    'nama_penerima': namaPenerima,
    'alamat_penerima': alamatPenerima,
    'phone': phone,
    'region': region,
    'street_address': streetAddress,
    'detail_note': detailNote,
    'label': label,
    'latitude': latitude,
    'longitude': longitude,
    'subtotal': subtotal,
    'ongkos_kirim': ongkosKirim,
    'discount_amount': diskon,
    'total': total,
    'poin_diberikan': poinDiberikan,
    'kurir_id': kurirId,
    'nama_kurir': namaKurir,
    'kurir_nama_petugas': kurirNamaPetugas,
    'kurir_telepon': kurirTelepon,
    'kurir_latitude': kurirLatitude,
    'kurir_longitude': kurirLongitude,
    'toko_latitude': tokoLatitude,
    'toko_longitude': tokoLongitude,
    'jarak_toko_ke_tujuan_km': jarakTokoKeTujuanKm,
    'jarak_kurir_ke_tujuan_km': jarakKurirKeTujuanKm,
    'estimasi_tiba_menit': estimasiTibaMenit,
    'alasan_pembatalan': alasanPembatalan,
    'catatan_admin_pembatalan': catatanAdminPembatalan,
    'dibatalkan_oleh': dibatalkanOleh,
    'dibatalkan_pada': dibatalkanPada,
    'dibayar_pada': dibayarPada,
    if (permintaanBatalStatus != null || permintaanBatalAlasan != null)
      'permintaan_batal': {
        'status': permintaanBatalStatus,
        'alasan': permintaanBatalAlasan,
        'rekening_tujuan': permintaanBatalRekening,
        'diminta_pada': permintaanBatalPada,
        'catatan_admin': permintaanBatalCatatanAdmin,
      },
    if (perluRefund || refundStatus != null)
      'refund': {
        'perlu_refund': perluRefund,
        'status': refundStatus,
        'jumlah': refundJumlah,
        'metode': refundMetode,
        'referensi': refundReferensi,
        'rekening_tujuan': refundRekeningTujuan,
        'catatan': refundCatatan,
        'dikembalikan_pada': refundedAt,
      },
    'kode_metode': kodeMetode,
    'nama_metode': namaMetode,
    'created_at': dibuatPada,
    'dikirim_at': dikirimAt,
    'selesai_at': selesaiAt,
    'pembayaran': pembayaran?.toJson(),
    'peringatan_pembayaran': peringatanPembayaran,
    'voucher': voucher?.toJson(),
    'items': items.map((item) => item.toJson()).toList(),
  };
}

int _bilangan(dynamic nilai) {
  if (nilai is int) return nilai;
  if (nilai is num) return nilai.toInt();

  return int.tryParse(nilai?.toString() ?? '') ?? 0;
}

double? _pecahan(dynamic nilai) {
  if (nilai == null) return null;
  if (nilai is num) return nilai.toDouble();

  return double.tryParse(nilai.toString());
}
