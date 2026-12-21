import '../konfigurasi/konfigurasi.dart';
import '../layanan/cache_lokal.dart';

/// Ringkasan ulasan pelanggan pada satu item pesanan.
class UlasanItemPesanan {
  final int id;
  final int rating;
  final String? komentar;
  final String? fotoUrl;
  final String? videoUrl;
  final String? createdAt;

  const UlasanItemPesanan({
    required this.id,
    required this.rating,
    this.komentar,
    this.fotoUrl,
    this.videoUrl,
    this.createdAt,
  });

  factory UlasanItemPesanan.fromJson(Map<String, dynamic> json) {
    return UlasanItemPesanan(
      id: _bilangan(json['id']),
      rating: _bilangan(json['rating']),
      komentar: json['komentar']?.toString(),
      fotoUrl: Konfigurasi.normalisasiUrlGambar(json['foto_url']?.toString()),
      videoUrl: Konfigurasi.normalisasiUrlGambar(json['video_url']?.toString()),
      createdAt: json['created_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'rating': rating,
    'komentar': komentar,
    'foto_url': fotoUrl,
    'video_url': videoUrl,
    'created_at': createdAt,
  };
}

/// Model detail pesanan (snapshot harga saat pembelian) sesuai PRD Bagian 5.
///
/// `harga_satuan`, `nama_produk`, dan `varian_nama` disalin oleh server saat
/// checkout, sehingga pesanan lama tidak berubah ketika harga produk berubah
/// (keputusan D-08).
class DetailPesanan {
  final int id;
  final int? produkId;
  final String namaProduk;
  final String? varianNama;
  final String? gambarUrl;
  final String kategori;
  final int hargaDasar;
  final int tambahanHarga;
  final int hargaSatuan;
  final int jumlah;
  final int subtotal;
  final String? tingkatPedas;
  final String? catatan;
  final UlasanItemPesanan? ulasanSaya;

  const DetailPesanan({
    required this.id,
    this.produkId,
    required this.namaProduk,
    this.varianNama,
    this.gambarUrl,
    this.kategori = 'Makanan',
    this.hargaDasar = 0,
    this.tambahanHarga = 0,
    required this.hargaSatuan,
    required this.jumlah,
    required this.subtotal,
    this.tingkatPedas,
    this.catatan,
    this.ulasanSaya,
  });

  String? get labelPedas => switch (tingkatPedas) {
    'tidak_pedas' => 'Tidak Pedas',
    'sedang' => 'Sedang',
    'pedas' => 'Pedas',
    'sangat_pedas' => 'Sangat Pedas',
    _ => null,
  };

  factory DetailPesanan.fromJson(Map<String, dynamic> json) {
    final ulasanRaw = json['ulasan_saya'];
    final ulasanSaya = ulasanRaw is Map
        ? UlasanItemPesanan.fromJson(Map<String, dynamic>.from(ulasanRaw))
        : null;
    final produkRaw = json['produk'] is Map ? json['produk'] as Map : null;
    final produkId = json['produk_id'] == null
        ? (produkRaw?['id'] == null ? null : _bilangan(produkRaw?['id']))
        : _bilangan(json['produk_id']);
    final namaProduk =
        json['nama_produk']?.toString() ??
        json['nama']?.toString() ??
        produkRaw?['nama']?.toString() ??
        'Menu';
    final infoCache = CacheLokal.cariInfoProduk(
      produkId: produkId,
      nama: namaProduk,
    );
    final gambarUrl =
        Konfigurasi.normalisasiUrlGambar(
          (json['gambar_url'] ?? produkRaw?['gambar_url'])?.toString(),
        ) ??
        infoCache?.gambarUrl;
    final kategoriRaw = (json['kategori'] ?? produkRaw?['kategori'])
        ?.toString()
        .trim();
    final kategori = (kategoriRaw == null || kategoriRaw.isEmpty)
        ? (infoCache?.kategori ?? 'Makanan')
        : kategoriRaw;

    CacheLokal.catatProdukMemori(
      produkId: produkId,
      nama: namaProduk,
      gambarUrl: gambarUrl,
      kategori: kategori,
    );

    return DetailPesanan(
      id: _bilangan(json['id']),
      produkId: produkId,
      namaProduk: namaProduk,
      varianNama: json['varian_nama']?.toString(),
      gambarUrl: gambarUrl,
      kategori: kategori,
      hargaDasar: _bilangan(json['harga_dasar']),
      tambahanHarga: _bilangan(json['tambahan_harga']),
      hargaSatuan: _bilangan(json['harga_satuan']),
      jumlah: _bilangan(json['jumlah']),
      subtotal: _bilangan(json['subtotal']),
      tingkatPedas: json['tingkat_pedas']?.toString(),
      catatan: json['catatan']?.toString(),
      ulasanSaya: ulasanSaya,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'produk_id': produkId,
    'nama_produk': namaProduk,
    'varian_nama': varianNama,
    if (gambarUrl != null) 'gambar_url': gambarUrl,
    'kategori': kategori,
    'harga_dasar': hargaDasar,
    'tambahan_harga': tambahanHarga,
    'harga_satuan': hargaSatuan,
    'jumlah': jumlah,
    'subtotal': subtotal,
    'tingkat_pedas': tingkatPedas,
    'catatan': catatan,
    if (ulasanSaya != null) 'ulasan_saya': ulasanSaya!.toJson(),
  };
}

int _bilangan(dynamic nilai) {
  if (nilai is int) return nilai;
  if (nilai is num) return nilai.toInt();

  return int.tryParse(nilai?.toString() ?? '') ?? 0;
}
