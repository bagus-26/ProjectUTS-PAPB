/// Model kurir internal toko sesuai `GET /api/kurir` (PRD Bagian 5 & 6.3).
class Kurir {
  final int id;
  final String nama;
  final String wilayah;
  final String? patokanNama;
  final double? patokanLatitude;
  final double? patokanLongitude;
  final double? jarakMinKm;
  final double? jarakMaksKm;
  final String? labelPatokanJarak;
  final int tarif;
  final int? ongkosKirim;
  final double? jarakKm;
  final bool disarankan;
  final bool aktif;
  final bool tersedia;
  final String? alasanTidakTersedia;
  final bool luarKota;

  const Kurir({
    required this.id,
    required this.nama,
    required this.wilayah,
    this.patokanNama,
    this.patokanLatitude,
    this.patokanLongitude,
    this.jarakMinKm,
    this.jarakMaksKm,
    this.labelPatokanJarak,
    required this.tarif,
    this.ongkosKirim,
    this.jarakKm,
    this.disarankan = false,
    this.aktif = true,
    this.tersedia = true,
    this.alasanTidakTersedia,
    this.luarKota = false,
  });

  int get tarifEfektif => ongkosKirim ?? tarif;

  factory Kurir.fromJson(Map<String, dynamic> json) {
    final alasanRaw = json['alasan_tidak_tersedia']?.toString().trim();
    final patokanRaw = json['patokan_nama']?.toString().trim();
    final labelPatokanRaw = json['label_patokan_jarak']?.toString().trim();

    return Kurir(
      id: _bilangan(json['id']),
      nama: json['nama']?.toString() ?? 'Kurir',
      wilayah: json['wilayah']?.toString() ?? '',
      patokanNama:
          (patokanRaw == null || patokanRaw.isEmpty) ? null : patokanRaw,
      patokanLatitude: _pecahan(json['patokan_latitude']),
      patokanLongitude: _pecahan(json['patokan_longitude']),
      jarakMinKm: _pecahan(json['jarak_min_km']),
      jarakMaksKm: _pecahan(json['jarak_maks_km']),
      labelPatokanJarak: (labelPatokanRaw == null || labelPatokanRaw.isEmpty)
          ? null
          : labelPatokanRaw,
      tarif: _bilangan(json['tarif']),
      ongkosKirim: json['ongkos_kirim'] == null
          ? null
          : _bilangan(json['ongkos_kirim']),
      jarakKm: _pecahan(json['jarak_km']),
      disarankan: _boole(json['disarankan'], nilaiAwal: false),
      aktif: _boole(json['aktif'], nilaiAwal: true),
      tersedia: _boole(json['tersedia'], nilaiAwal: true),
      alasanTidakTersedia:
          (alasanRaw == null || alasanRaw.isEmpty) ? null : alasanRaw,
      luarKota: _boole(json['luar_kota'], nilaiAwal: false),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nama': nama,
    'wilayah': wilayah,
    if (patokanNama != null) 'patokan_nama': patokanNama,
    if (patokanLatitude != null) 'patokan_latitude': patokanLatitude,
    if (patokanLongitude != null) 'patokan_longitude': patokanLongitude,
    if (jarakMinKm != null) 'jarak_min_km': jarakMinKm,
    if (jarakMaksKm != null) 'jarak_maks_km': jarakMaksKm,
    if (labelPatokanJarak != null) 'label_patokan_jarak': labelPatokanJarak,
    'tarif': tarif,
    if (ongkosKirim != null) 'ongkos_kirim': ongkosKirim,
    if (jarakKm != null) 'jarak_km': jarakKm,
    'disarankan': disarankan,
    'aktif': aktif,
    'tersedia': tersedia,
    if (alasanTidakTersedia != null)
      'alasan_tidak_tersedia': alasanTidakTersedia,
    'luar_kota': luarKota,
  };
}

double? _pecahan(dynamic nilai) {
  if (nilai == null) return null;
  if (nilai is num) return nilai.toDouble();
  return double.tryParse(nilai.toString());
}

int _bilangan(dynamic nilai) {
  if (nilai is int) return nilai;
  if (nilai is num) return nilai.toInt();

  return int.tryParse(nilai?.toString() ?? '') ?? 0;
}

bool _boole(dynamic nilai, {required bool nilaiAwal}) {
  return switch (nilai) {
    bool b => b,
    int i => i == 1,
    String s => s == '1' || s.toLowerCase() == 'true',
    _ => nilaiAwal,
  };
}
