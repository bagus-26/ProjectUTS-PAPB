/// Informasi operasional toko yang diambil langsung dari panel Admin (`GET /api/toko`).
class InfoToko {
  final String nama;
  final String jamBuka;
  final String jamTutup;
  final bool tutupManual;
  final bool buka;
  final String pesan;

  const InfoToko({
    required this.nama,
    required this.jamBuka,
    required this.jamTutup,
    required this.tutupManual,
    required this.buka,
    required this.pesan,
  });

  String get rentangJam => '$jamBuka–$jamTutup WIB';

  String get labelStatus => buka
      ? 'Buka Sekarang'
      : (tutupManual ? 'Ditutup Sementara' : 'Sedang Tutup');

  factory InfoToko.fromJson(Map<String, dynamic> json) {
    return InfoToko(
      nama: json['nama']?.toString() ?? 'MakanYuk!',
      jamBuka: json['jam_buka']?.toString() ?? '08:00',
      jamTutup: json['jam_tutup']?.toString() ?? '21:00',
      tutupManual: json['tutup_manual'] == true,
      buka: json['buka'] == true,
      pesan: json['pesan']?.toString() ?? '',
    );
  }
}
