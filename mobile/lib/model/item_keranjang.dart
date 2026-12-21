import '../konfigurasi/konfigurasi.dart';
import '../layanan/cache_lokal.dart';
import 'varian_produk.dart';

/// Model item keranjang sesuai respons `GET /api/keranjang` (PRD Bagian 6.5).
class ItemKeranjang {
  final int id;
  final int produkId;
  final String nama;
  final String? gambarUrl;
  final String kategori;
  final VarianProduk? varian;
  final String? tingkatPedas;
  final String? catatan;
  final int hargaSatuan;
  final int jumlah;
  final int subtotal;

  const ItemKeranjang({
    required this.id,
    required this.produkId,
    required this.nama,
    this.gambarUrl,
    this.kategori = 'Makanan',
    this.varian,
    this.tingkatPedas,
    this.catatan,
    required this.hargaSatuan,
    required this.jumlah,
    required this.subtotal,
  });

  /// Label tingkat pedas untuk tampilan, mis. `tidak_pedas` → `Tidak Pedas`.
  String? get labelPedas => switch (tingkatPedas) {
    'tidak_pedas' => 'Tidak Pedas',
    'sedang' => 'Sedang',
    'pedas' => 'Pedas',
    'sangat_pedas' => 'Sangat Pedas',
    _ => null,
  };

  factory ItemKeranjang.fromJson(Map<String, dynamic> json) {
    final varianRaw = json['varian'];
    final produkRaw = json['produk'] is Map ? json['produk'] as Map : null;
    final produkId = _bilangan(json['produk_id']);
    final nama =
        json['nama']?.toString() ?? produkRaw?['nama']?.toString() ?? 'Menu';
    final infoCache = CacheLokal.cariInfoProduk(produkId: produkId, nama: nama);
    final gambarUrl =
        Konfigurasi.normalisasiUrlGambar(
          (json['gambar_url'] ?? produkRaw?['gambar_url'])?.toString(),
        ) ??
        infoCache?.gambarUrl;
    final katRaw = (json['kategori'] ?? produkRaw?['kategori'])
        ?.toString()
        .trim();
    final kategori = (katRaw == null || katRaw.isEmpty)
        ? (infoCache?.kategori ?? 'Makanan')
        : katRaw;

    CacheLokal.catatProdukMemori(
      produkId: produkId > 0 ? produkId : null,
      nama: nama,
      gambarUrl: gambarUrl,
      kategori: kategori,
    );

    return ItemKeranjang(
      id: _bilangan(json['id']),
      produkId: produkId,
      nama: nama,
      gambarUrl: gambarUrl,
      kategori: kategori,
      varian: varianRaw is Map
          ? VarianProduk.fromJson(Map<String, dynamic>.from(varianRaw))
          : null,
      tingkatPedas: json['tingkat_pedas']?.toString(),
      catatan: json['catatan']?.toString(),
      hargaSatuan: _bilangan(json['harga_satuan']),
      jumlah: _bilangan(json['jumlah']),
      subtotal: _bilangan(json['subtotal']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'produk_id': produkId,
    'nama': nama,
    if (gambarUrl != null) 'gambar_url': gambarUrl,
    'kategori': kategori,
    'varian': varian?.toJson(),
    'tingkat_pedas': tingkatPedas,
    'catatan': catatan,
    'harga_satuan': hargaSatuan,
    'jumlah': jumlah,
    'subtotal': subtotal,
  };
}

int _bilangan(dynamic nilai) {
  if (nilai is int) return nilai;
  if (nilai is num) return nilai.toInt();

  return int.tryParse(nilai?.toString() ?? '') ?? 0;
}
