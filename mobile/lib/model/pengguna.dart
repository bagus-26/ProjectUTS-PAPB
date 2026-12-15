/// Data akun pelanggan hasil autentikasi dan `GET /api/auth/me`.
class Pengguna {
  final int id;
  final String nama;
  final String? email;
  final String? emailVerifiedAt;
  final String? phone;
  final String? phoneVerifiedAt;
  final String? avatar;

  const Pengguna({
    required this.id,
    required this.nama,
    this.email,
    this.emailVerifiedAt,
    this.phone,
    this.phoneVerifiedAt,
    this.avatar,
  });

  bool get emailTerverifikasi =>
      emailVerifiedAt != null && emailVerifiedAt!.isNotEmpty;

  bool get phoneTerverifikasi =>
      phoneVerifiedAt != null && phoneVerifiedAt!.isNotEmpty;

  factory Pengguna.fromJson(Map<String, dynamic> json) {
    return Pengguna(
      id: _bilangan(json['id']),
      nama: json['nama']?.toString() ?? 'Pelanggan',
      email: json['email']?.toString(),
      emailVerifiedAt: json['email_verified_at']?.toString(),
      phone: json['phone']?.toString(),
      phoneVerifiedAt: json['phone_verified_at']?.toString(),
      avatar: json['avatar']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nama': nama,
    'email': email,
    'email_verified_at': emailVerifiedAt,
    'phone': phone,
    'phone_verified_at': phoneVerifiedAt,
    'avatar': avatar,
  };
}

int _bilangan(dynamic nilai) {
  if (nilai is int) return nilai;
  if (nilai is num) return nilai.toInt();

  return int.tryParse(nilai?.toString() ?? '') ?? 0;
}
