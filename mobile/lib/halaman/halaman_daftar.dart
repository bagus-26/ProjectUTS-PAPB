import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../layanan/layanan_google.dart';
import '../layanan/sesi_auth.dart';
import '../pengelola/pengelola_auth.dart';
import '../umum/tema_warna.dart';
import '../widget/dekorasi_autentikasi.dart';
import 'halaman_utama.dart';
import '../umum/bahasa.dart';

/// Halaman Daftar Akun MakanYuk! (Screen 5).
class HalamanDaftar extends StatefulWidget {
  const HalamanDaftar({super.key});

  @override
  State<HalamanDaftar> createState() => _HalamanDaftarState();
}

class _HalamanDaftarState extends State<HalamanDaftar> {
  final LayananApi _api = LayananApi();
  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _sembunyikanPassword = true;
  bool _sedangDaftar = false;
  bool _sedangGoogle = false;
  String? _galatNama;
  String? _galatEmail;
  String? _galatPhone;
  String? _galatPassword;
  String? _galatUmum;

  @override
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _sedangProses => _sedangDaftar || _sedangGoogle;

  Future<void> _daftar() async {
    final nama = _namaController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;

    String? eNama;
    String? eEmail;
    String? ePhone;
    String? ePassword;

    if (nama.length < 3) {
      eNama = 'Nama lengkap minimal 3 karakter.';
    }
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      eEmail = 'Masukkan alamat email yang valid.';
    }
    if (phone.length < 8) {
      ePhone = 'Nomor handphone minimal 8 digit.';
    }
    if (password.length < 6) {
      ePassword = 'Password minimal 6 karakter.';
    }

    if (eNama != null || eEmail != null || ePhone != null || ePassword != null) {
      setState(() {
        _galatNama = eNama;
        _galatEmail = eEmail;
        _galatPhone = ePhone;
        _galatPassword = ePassword;
        _galatUmum = null;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _sedangDaftar = true;
      _galatNama = null;
      _galatEmail = null;
      _galatPhone = null;
      _galatPassword = null;
      _galatUmum = null;
    });

    try {
      final hasil = await _api.daftarAkun(
        nama: nama,
        email: email,
        phone: phone,
        password: password,
      );
      if (mounted) {
        try {
          await context.read<PengelolaAuth>().simpanSesi(
            tokenBaru: hasil.token,
            penggunaBaru: hasil.pengguna,
          );
        } on ProviderNotFoundException {
          await SesiAuth.simpan(
            tokenBaru: hasil.token,
            penggunaBaru: hasil.pengguna,
          );
        }
      } else {
        await SesiAuth.simpan(
          tokenBaru: hasil.token,
          penggunaBaru: hasil.pengguna,
        );
      }

      if (!mounted) return;
      _bukaBeranda();
    } on GalatApi catch (galat) {
      if (!mounted) return;
      if (galat.jenis == JenisGalat.validasi && galat.errors != null) {
        final e = galat.errors!;
        setState(() {
          _galatNama = e['nama']?.first;
          _galatEmail = e['email']?.first;
          _galatPhone = e['phone']?.first;
          _galatPassword = e['password']?.first;
          _galatUmum = (_galatNama == null &&
                  _galatEmail == null &&
                  _galatPhone == null &&
                  _galatPassword == null)
              ? galat.pesan
              : null;
        });
      } else {
        setState(() => _galatUmum = galat.pesan);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _galatUmum = 'Pendaftaran gagal. Periksa sambungan dan coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() => _sedangDaftar = false);
      }
    }
  }

  Future<void> _daftarDenganGoogle() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _sedangGoogle = true;
      _galatUmum = null;
    });

    final galat = await LayananGoogle.masukDanSimpanSesi(
      _api,
      labelAksi: Bahasa.t('Daftar'),
    );
    if (!mounted) return;

    setState(() => _sedangGoogle = false);
    if (galat == null) {
      try {
        context.read<PengelolaAuth>().sinkronDariSesi();
      } on ProviderNotFoundException {
        // Opsional saat pengujian widget terisolasi tanpa MultiProvider.
      }
      _bukaBeranda();
    } else {
      setState(() => _galatUmum = galat);
    }
  }

  void _bukaBeranda() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HalamanUtama()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lebarLayar = MediaQuery.of(context).size.width;
    final lebarLogo = (lebarLayar * 0.42).clamp(140.0, 182.0);
    final gelap = TemaWarna.isGelap(context);

    return Scaffold(
      backgroundColor: gelap ? TemaWarna.gelapLatar : Colors.white,
      body: LatarOrnamenAutentikasi(
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(30, 82, 30, 20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          LogoMakanYuk(lebar: lebarLogo),
                          const SizedBox(height: 10),
                          Teks(
                            'Daftar Akun',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: TemaAutentikasi.fontFamily,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: TemaWarna.teksJudul(context),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Teks(
                            'Yuk, buat akun untuk mulai\npesan makanan favoritmu!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: TemaAutentikasi.fontFamily,
                              fontSize: 12.5,
                              height: 1.4,
                              color: gelap
                                  ? TemaWarna.gelapTeksSekunder
                                  : TemaAutentikasi.teksSubjudul,
                            ),
                          ),
                          const SizedBox(height: 14),
                          InputPilAutentikasi(
                            controller: _namaController,
                            hintText: 'Nama Lengkap',
                            ikon: Icons.person,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            pesanGalat: _galatNama,
                            onChanged: (_) {
                              if (_galatNama != null || _galatUmum != null) {
                                setState(() {
                                  _galatNama = null;
                                  _galatUmum = null;
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 10),
                          InputPilAutentikasi(
                            controller: _emailController,
                            hintText: 'Email',
                            ikon: Icons.mail,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            pesanGalat: _galatEmail,
                            onChanged: (_) {
                              if (_galatEmail != null || _galatUmum != null) {
                                setState(() {
                                  _galatEmail = null;
                                  _galatUmum = null;
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 10),
                          InputPilAutentikasi(
                            controller: _phoneController,
                            hintText: 'Nomor Handphone',
                            ikon: Icons.phone,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            pesanGalat: _galatPhone,
                            onChanged: (_) {
                              if (_galatPhone != null || _galatUmum != null) {
                                setState(() {
                                  _galatPhone = null;
                                  _galatUmum = null;
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 10),
                          InputPilAutentikasi(
                            controller: _passwordController,
                            hintText: 'Password',
                            ikon: Icons.lock,
                            isPassword: true,
                            sembunyikanTeks: _sembunyikanPassword,
                            saatToggleSembunyi: () {
                              setState(() {
                                _sembunyikanPassword = !_sembunyikanPassword;
                              });
                            },
                            textInputAction: TextInputAction.done,
                            pesanGalat: _galatPassword,
                            onChanged: (_) {
                              if (_galatPassword != null || _galatUmum != null) {
                                setState(() {
                                  _galatPassword = null;
                                  _galatUmum = null;
                                });
                              }
                            },
                            onSubmitted: (_) {
                              if (!_sedangProses) _daftar();
                            },
                          ),
                          if (_galatUmum != null) ...[
                            const SizedBox(height: 10),
                            Teks(
                              _galatUmum!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: TemaAutentikasi.fontFamily,
                                fontSize: 12.5,
                                height: 1.4,
                                color: TemaAutentikasi.merahGalat,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          TombolPilCokelat(
                            teks: 'Daftar',
                            sedangMemuat: _sedangDaftar,
                            onPressed: _sedangProses ? null : _daftar,
                          ),
                          const SizedBox(height: 12),
                          const PemisahDenganTeks(teks: 'atau daftar dengan'),
                          const SizedBox(height: 6),
                          Semantics(
                            button: true,
                            label: Bahasa.t('Daftar dengan Google'),
                            child: Tooltip(
                              message: Bahasa.t('Daftar dengan Google'),
                              child: InkWell(
                                onTap: _sedangProses ? null : _daftarDenganGoogle,
                                borderRadius: BorderRadius.circular(24),
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: _sedangGoogle
                                      ? const SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: TemaAutentikasi.cokelatBlob,
                                          ),
                                        )
                                      : const IkonGoogle(ukuran: 26),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TautanBawahAutentikasi(
                            awalan: 'Sudah punya akun? ',
                            aksi: 'Login di sini >',
                            onTap: _sedangProses
                                ? null
                                : () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                left: 10,
                child: TombolKembaliAuth(
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
