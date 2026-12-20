import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../layanan/layanan_google.dart';
import '../layanan/sesi_auth.dart';
import '../pengelola/pengelola_auth.dart';
import '../umum/tema_warna.dart';
import '../widget/dekorasi_autentikasi.dart';
import 'halaman_daftar.dart';
import 'halaman_lupa_password.dart';
import 'halaman_onboarding.dart';
import 'halaman_utama.dart';
import '../umum/bahasa.dart';

/// Halaman Login MakanYuk! (Screen 4): Username/Email + Password dan Google Sign-In.
class HalamanLogin extends StatefulWidget {
  const HalamanLogin({super.key});

  @override
  State<HalamanLogin> createState() => _HalamanLoginState();
}

class _HalamanLoginState extends State<HalamanLogin> {
  final LayananApi _api = LayananApi();
  final TextEditingController _identitasController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _sembunyikanPassword = true;
  bool _sedangLogin = false;
  bool _sedangGoogle = false;
  String? _galatIdentitas;
  String? _galatPassword;
  String? _galatUmum;

  @override
  void dispose() {
    _identitasController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _sedangProses => _sedangLogin || _sedangGoogle;

  Future<void> _kembali() async {
    final popped = await Navigator.of(context).maybePop();
    if (!popped && mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => const HalamanOnboarding(halamanAwal: 1),
        ),
      );
    }
  }

  Future<void> _masukDenganKredensial() async {
    final identitas = _identitasController.text.trim();
    final password = _passwordController.text;

    String? galatId;
    String? galatPw;
    if (identitas.isEmpty) {
      galatId = 'Username atau email wajib diisi.';
    }
    if (password.isEmpty) {
      galatPw = 'Password wajib diisi.';
    }

    if (galatId != null || galatPw != null) {
      setState(() {
        _galatIdentitas = galatId;
        _galatPassword = galatPw;
        _galatUmum = null;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _sedangLogin = true;
      _galatIdentitas = null;
      _galatPassword = null;
      _galatUmum = null;
    });

    try {
      final hasil = await _api.masukDenganKredensial(
        identitas: identitas,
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
        setState(() {
          _galatIdentitas = galat.errors!['identitas']?.first;
          _galatPassword = galat.errors!['password']?.first;
          _galatUmum = (_galatIdentitas == null && _galatPassword == null)
              ? galat.pesan
              : null;
        });
      } else {
        setState(() => _galatUmum = galat.pesan);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _galatUmum = 'Login gagal. Periksa sambungan dan coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() => _sedangLogin = false);
      }
    }
  }

  Future<void> _masukDenganGoogle() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _sedangGoogle = true;
      _galatUmum = null;
    });

    final galat = await LayananGoogle.masukDanSimpanSesi(
      _api,
      labelAksi: Bahasa.t('Login'),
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

  void _bukaDaftar() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const HalamanDaftar()),
    );
  }

  void _bukaLupaPassword() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const HalamanLupaPassword()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lebarLayar = MediaQuery.of(context).size.width;
    final tinggiLayar = MediaQuery.of(context).size.height;
    final lebarLogo = (lebarLayar * 0.56).clamp(175.0, 235.0);
    final gelap = TemaWarna.isGelap(context);

    return Scaffold(
      backgroundColor: gelap ? TemaWarna.gelapLatar : Colors.white,
      body: LatarOrnamenAutentikasi(
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(30, 56, 30, 28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(height: (tinggiLayar * 0.055).clamp(24, 54)),
                          LogoMakanYuk(lebar: lebarLogo),
                          SizedBox(height: (tinggiLayar * 0.055).clamp(28, 48)),
                          InputPilAutentikasi(
                            controller: _identitasController,
                            hintText: 'Username / Email',
                            ikon: Icons.person,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            pesanGalat: _galatIdentitas,
                            onChanged: (_) {
                              if (_galatIdentitas != null || _galatUmum != null) {
                                setState(() {
                                  _galatIdentitas = null;
                                  _galatUmum = null;
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 14),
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
                              if (!_sedangProses) _masukDenganKredensial();
                            },
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _sedangProses ? null : _bukaLupaPassword,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Teks(
                                'Lupa password?',
                                style: TextStyle(
                                  fontFamily: TemaAutentikasi.fontFamily,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: TemaWarna.teksJudul(context),
                                ),
                              ),
                            ),
                          ),
                          if (_galatUmum != null) ...[
                            const SizedBox(height: 12),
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
                          const SizedBox(height: 18),
                          TombolPilCokelat(
                            teks: 'Login',
                            sedangMemuat: _sedangLogin,
                            onPressed: _sedangProses
                                ? null
                                : _masukDenganKredensial,
                          ),
                          const SizedBox(height: 16),
                          const PemisahDenganTeks(teks: 'atau'),
                          const SizedBox(height: 16),
                          _tombolGoogle(),
                          const SizedBox(height: 18),
                          TautanBawahAutentikasi(
                            awalan: 'Belum punya akun? ',
                            aksi: 'Daftar di sini >',
                            onTap: _sedangProses ? null : _bukaDaftar,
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
                child: TombolKembaliAuth(onPressed: _kembali),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tombolGoogle() {
    final gelap = TemaWarna.isGelap(context);
    return Semantics(
      button: true,
      label: Bahasa.t('Login dengan Google'),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: double.infinity,
          minHeight: 48,
        ),
        child: OutlinedButton(
        onPressed: _sedangProses ? null : _masukDenganGoogle,
        style: OutlinedButton.styleFrom(
          backgroundColor: gelap ? TemaWarna.gelapKartu : Colors.white,
          foregroundColor: TemaWarna.teksJudul(context),
          side: BorderSide(
            color: gelap ? TemaWarna.gelapGaris : TemaAutentikasi.cokelatBlob,
            width: 1.25,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
        child: _sedangGoogle
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: TemaAutentikasi.cokelatBlob,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const IkonGoogle(ukuran: 20),
                  const SizedBox(width: 10),
                  Teks(
                    'Login dengan Google',
                    style: TextStyle(
                      fontFamily: TemaAutentikasi.fontFamily,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: TemaWarna.teksJudul(context),
                    ),
                  ),
                ],
              ),
        ),
      ),
    );
  }
}
