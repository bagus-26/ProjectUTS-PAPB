import 'package:flutter/material.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../umum/tema_warna.dart';
import '../widget/dekorasi_autentikasi.dart';
import '../umum/bahasa.dart';

/// Halaman pemulihan password 2 tahap: minta OTP lalu konfirmasi reset password.
class HalamanLupaPassword extends StatefulWidget {
  const HalamanLupaPassword({super.key});

  @override
  State<HalamanLupaPassword> createState() => _HalamanLupaPasswordState();
}

class _HalamanLupaPasswordState extends State<HalamanLupaPassword> {
  final LayananApi _api = LayananApi();
  final TextEditingController _identitasController = TextEditingController();
  final TextEditingController _kodeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _tahapKonfirmasi = false;
  bool _sembunyikanPassword = true;
  bool _sedangMemuat = false;
  String? _galatIdentitas;
  String? _galatKode;
  String? _galatPassword;
  String? _galatUmum;
  String? _infoSukses;

  @override
  void dispose() {
    _identitasController.dispose();
    _kodeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _kirimKode() async {
    final identitas = _identitasController.text.trim();
    if (identitas.isEmpty) {
      setState(() => _galatIdentitas = 'Email, username, atau nomor HP wajib diisi.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _sedangMemuat = true;
      _galatIdentitas = null;
      _galatUmum = null;
      _infoSukses = null;
    });

    try {
      await _api.mintaResetPassword(identitas);
      if (!mounted) return;
      setState(() {
        _tahapKonfirmasi = true;
        _infoSukses =
            'Kode reset 6 digit telah dikirimkan ke email / notifikasi akun terdaftar.';
      });
    } on GalatApi catch (galat) {
      if (!mounted) return;
      setState(() => _galatUmum = galat.pesan);
    } catch (_) {
      if (!mounted) return;
      setState(() => _galatUmum = 'Gagal mengirim permintaan reset password.');
    } finally {
      if (mounted) setState(() => _sedangMemuat = false);
    }
  }

  Future<void> _simpanPasswordBaru() async {
    final identitas = _identitasController.text.trim();
    final kode = _kodeController.text.trim();
    final password = _passwordController.text;

    String? eKode;
    String? ePassword;
    if (kode.length != 6) eKode = 'Kode reset harus 6 digit.';
    if (password.length < 6) ePassword = 'Password baru minimal 6 karakter.';

    if (eKode != null || ePassword != null) {
      setState(() {
        _galatKode = eKode;
        _galatPassword = ePassword;
        _galatUmum = null;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _sedangMemuat = true;
      _galatKode = null;
      _galatPassword = null;
      _galatUmum = null;
    });

    try {
      await _api.resetPassword(
        identitas: identitas,
        kode: kode,
        password: password,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Teks('Password berhasil direset. Silakan login kembali.'),
        ),
      );
      Navigator.of(context).pop();
    } on GalatApi catch (galat) {
      if (!mounted) return;
      if (galat.jenis == JenisGalat.validasi && galat.errors != null) {
        setState(() {
          _galatKode = galat.errors!['kode']?.first;
          _galatPassword = galat.errors!['password']?.first;
          _galatUmum = (_galatKode == null && _galatPassword == null)
              ? galat.pesan
              : null;
        });
      } else {
        setState(() => _galatUmum = galat.pesan);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _galatUmum = 'Gagal mereset password. Coba lagi.');
    } finally {
      if (mounted) setState(() => _sedangMemuat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lebarLogo = (MediaQuery.of(context).size.width * 0.44).clamp(145.0, 185.0);
    final gelap = TemaWarna.isGelap(context);

    return Scaffold(
      backgroundColor: gelap ? TemaWarna.gelapLatar : Colors.white,
      body: LatarOrnamenAutentikasi(
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(30, 68, 30, 28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          LogoMakanYuk(lebar: lebarLogo),
                          const SizedBox(height: 16),
                          Teks(
                            'Lupa Password',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: TemaAutentikasi.fontFamily,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: TemaWarna.teksJudul(context),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Teks(
                            _tahapKonfirmasi
                                ? 'Masukkan kode 6 digit dan password barumu.'
                                : 'Masukkan email atau username akunmu untuk menerima kode reset.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: TemaAutentikasi.fontFamily,
                              fontSize: 12.5,
                              height: 1.45,
                              color: gelap
                                  ? TemaWarna.gelapTeksSekunder
                                  : TemaAutentikasi.teksSubjudul,
                            ),
                          ),
                          const SizedBox(height: 20),
                          InputPilAutentikasi(
                            controller: _identitasController,
                            hintText: 'Email / Username / Nomor HP',
                            ikon: Icons.person,
                            keyboardType: TextInputType.emailAddress,
                            pesanGalat: _galatIdentitas,
                            onChanged: (_) {
                              if (_galatIdentitas != null) {
                                setState(() => _galatIdentitas = null);
                              }
                            },
                          ),
                          if (_tahapKonfirmasi) ...[
                            const SizedBox(height: 12),
                            InputPilAutentikasi(
                              controller: _kodeController,
                              hintText: 'Kode Reset (6 digit)',
                              ikon: Icons.pin_outlined,
                              keyboardType: TextInputType.number,
                              pesanGalat: _galatKode,
                              onChanged: (_) {
                                if (_galatKode != null) {
                                  setState(() => _galatKode = null);
                                }
                              },
                            ),
                            const SizedBox(height: 12),
                            InputPilAutentikasi(
                              controller: _passwordController,
                              hintText: 'Password Baru',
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
                                if (_galatPassword != null) {
                                  setState(() => _galatPassword = null);
                                }
                              },
                            ),
                          ],
                          if (_infoSukses != null) ...[
                            const SizedBox(height: 12),
                            Teks(
                              _infoSukses!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: TemaAutentikasi.fontFamily,
                                fontSize: 12,
                                color: Color(0xFF2E7D32),
                              ),
                            ),
                          ],
                          if (_galatUmum != null) ...[
                            const SizedBox(height: 12),
                            Teks(
                              _galatUmum!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: TemaAutentikasi.fontFamily,
                                fontSize: 12.5,
                                color: TemaAutentikasi.merahGalat,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          TombolPilCokelat(
                            teks: _tahapKonfirmasi ? 'Simpan Password' : 'Kirim Kode Reset',
                            sedangMemuat: _sedangMemuat,
                            onPressed: _sedangMemuat
                                ? null
                                : (_tahapKonfirmasi ? _simpanPasswordBaru : _kirimKode),
                          ),
                          if (!_tahapKonfirmasi) ...[
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: () => setState(() => _tahapKonfirmasi = true),
                              child: Teks(
                                'Sudah punya kode? Masukkan di sini',
                                style: TextStyle(
                                  fontFamily: TemaAutentikasi.fontFamily,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: TemaWarna.teksJudul(context),
                                ),
                              ),
                            ),
                          ],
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
