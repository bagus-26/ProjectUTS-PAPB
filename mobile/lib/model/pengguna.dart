/// Data akun pelanggan hasil autentikasi dan `GET /api/auth/me`.
class Pengguna {
  final int id;
  final String nama;
  final String? email;
  final String? phone;
  final String? avatar;

  const Pengguna({
    required this.id,
    required this.nama,
    this.email,
    this.phone,
    this.avatar,
  });

  factory Pengguna.fromJson(Map<String, dynamic> json) {
    return Pengguna(
      id: _bilangan(json['id']),
      nama: json['nama']?.toString() ?? 'Pelanggan',
      email: json['email']?.toString(),
      phone: json['phone']?.toString(),
      avatar: json['avatar']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nama': nama,
    'email': email,
    'phone': phone,
    'avatar': avatar,
  };
}

int _bilangan(dynamic nilai) {
  if (nilai is int) return nilai;
  if (nilai is num) return nilai.toInt();

  return int.tryParse(nilai?.toString() ?? '') ?? 0;
}
