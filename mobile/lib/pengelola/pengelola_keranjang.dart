import 'package:flutter/foundation.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../model/isi_keranjang.dart';
import '../model/item_keranjang.dart';
import '../model/ringkasan_keranjang.dart';
import '../umum/keadaan_muat.dart';

/// Alias penamaan standar audit UAS untuk Provider keranjang belanja.
typedef CartProvider = PengelolaKeranjang;

/// Pengelola state keranjang belanja berbasis [ChangeNotifier] (`FR-MOB-02`).
///
/// Seluruh perhitungan harga, subtotal, dan total tetap bersumber dari server
/// (`LayananApi`), sementara UI bereaksi otomatis lewat `notifyListeners()`.
class PengelolaKeranjang extends ChangeNotifier {
  PengelolaKeranjang(this._api);

  final LayananApi _api;

  KeadaanMuat _keadaan = KeadaanMuat.memuat;
  IsiKeranjang? _isi;
  GalatApi? _galat;
  final Set<int> _sedangDiproses = <int>{};

  KeadaanMuat get keadaan => _keadaan;
  IsiKeranjang? get isi => _isi;
  List<ItemKeranjang> get items => _isi?.items ?? const [];
  int get jumlahItem => _isi?.jumlahItem ?? 0;
  int get subtotal => _isi?.ringkasan.subtotal ?? 0;
  RingkasanKeranjang get ringkasan =>
      _isi?.ringkasan ?? const RingkasanKeranjang(subtotal: 0);
  GalatApi? get galat => _galat;
  bool get kosong => _isi?.kosong ?? true;

  bool sedangMemproses(int itemId) => _sedangDiproses.contains(itemId);

  Future<void> segarkan({bool tampilkanMemuat = false}) async {
    if (tampilkanMemuat) {
      _keadaan = KeadaanMuat.memuat;
      _galat = null;
      notifyListeners();
    }

    try {
      final hasil = await _api.ambilKeranjang();
      _isi = hasil;
      _galat = null;
      _keadaan = hasil.kosong ? KeadaanMuat.kosong : KeadaanMuat.berhasil;
    } on GalatApi catch (g) {
      _galat = g;
      _keadaan = KeadaanMuat.galat;
    } catch (_) {
      _galat = GalatApi.umum();
      _keadaan = KeadaanMuat.galat;
    }

    notifyListeners();
  }

  Future<void> tambahItem({
    required int produkId,
    required int jumlah,
    int? varianId,
    String? tingkatPedas,
    String? catatan,
  }) async {
    await _api.tambahKeKeranjang(
      produkId: produkId,
      jumlah: jumlah,
      varianId: varianId,
      tingkatPedas: tingkatPedas,
      catatan: catatan,
    );
    await segarkan();
  }

  Future<void> ubahJumlah(ItemKeranjang item, int jumlahBaru) async {
    if (_sedangDiproses.contains(item.id) || jumlahBaru == item.jumlah) return;

    _sedangDiproses.add(item.id);
    notifyListeners();
    try {
      await _api.ubahJumlahKeranjang(id: item.id, jumlah: jumlahBaru);
      await segarkan();
    } finally {
      _sedangDiproses.remove(item.id);
      notifyListeners();
    }
  }

  Future<void> hapusItem(ItemKeranjang item) async {
    if (_sedangDiproses.contains(item.id)) return;

    _sedangDiproses.add(item.id);
    notifyListeners();
    try {
      await _api.hapusItemKeranjang(item.id);
      await segarkan();
    } finally {
      _sedangDiproses.remove(item.id);
      notifyListeners();
    }
  }

  void kosongkan() {
    _isi = const IsiKeranjang(
      items: [],
      jumlahItem: 0,
      ringkasan: RingkasanKeranjang(subtotal: 0),
    );
    _galat = null;
    _keadaan = KeadaanMuat.kosong;
    _sedangDiproses.clear();
    notifyListeners();
  }
}
