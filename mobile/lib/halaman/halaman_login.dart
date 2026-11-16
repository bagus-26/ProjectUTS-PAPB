import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../layanan/layanan_google.dart';
import '../layanan/sesi_auth.dart';
import '../umum/tema_warna.dart';
import 'halaman_utama.dart';

/// Login pelanggan dengan Google. Login pertama sekaligus mendaftarkan akun.
class HalamanLogin extends StatefulWidget {
  const HalamanLogin({super.key});

  @override
  State<HalamanLogin> createState() => _HalamanLoginState();
}

class _HalamanLoginState extends State<HalamanLogin> {
  final LayananApi _api = LayananApi();

  bool _sedangMasuk = false;
  String? _galat;

  Future<void> _masukDenganGoogle() async {
    setState(() {
      _sedangMasuk = true;
      _galat = null;
    });

    try {
      final idToken = await LayananGoogle.masuk();

      if (idToken == null || idToken.isEmpty) {
        throw const LayananGoogleException(
          'ID token Google tidak tersedia. Periksa konfigurasi OAuth server.',
        );
      }

      final hasil = await _api.masukDenganGoogle(idToken);
      await SesiAuth.simpan(
        tokenBaru: hasil.token,
        penggunaBaru: hasil.pengguna,
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const HalamanUtama()),
      );
    } on GoogleSignInException catch (galat) {
      debugPrint('Google Sign-In exception: $galat');
      _tampilkanGalat(
        'Login Google gagal (kode: ${galat.code}). '
        'Periksa konfigurasi OAuth dan coba lagi.',
      );
    } on GalatApi catch (galat) {
      _tampilkanGalat(galat.pesan);
    } on LayananGoogleException catch (galat) {
      _tampilkanGalat(galat.pesan);
    } catch (_) {
      _tampilkanGalat('Login gagal. Periksa sambungan dan coba lagi.');
    } finally {
      if (mounted) {
        setState(() => _sedangMasuk = false);
      }
    }
  }

  void _tampilkanGalat(String pesan) {
    if (!mounted) return;
    setState(() => _galat = pesan);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaWarna.latarKrem,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/splash.png',
                    width: 112,
                    height: 112,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 112,
                      height: 112,
                      decoration: const BoxDecoration(
                        color: TemaWarna.cokelatUtama,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.restaurant_rounded,
                        size: 60,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Masuk ke MakanYuk!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: TemaWarna.cokelatTua,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Pesan makanan favoritmu dan simpan riwayat pesanan '
                    'dengan satu akun Google.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: TemaWarna.teksSekunder,
                    ),
                  ),
                  const SizedBox(height: 36),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: _sedangMasuk ? null : _masukDenganGoogle,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: TemaWarna.teksUtama,
                        disabledBackgroundColor: Colors.white,
                        side: const BorderSide(color: TemaWarna.garisAbu),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: _sedangMasuk
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'G',
                              style: TextStyle(
                                fontSize: 24,
                                height: 1,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF4285F4),
                              ),
                            ),
                      label: Text(
                        _sedangMasuk
                            ? 'Menghubungkan...'
                            : 'Lanjutkan dengan Google',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (_galat != null) ...[
                    const SizedBox(height: 18),
                    Text(
                      _galat!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: TemaWarna.merahHabis,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  const Text(
                    'Dengan melanjutkan, akun pelanggan dibuat otomatis dari '
                    'akun Google Anda. Tidak ada kata sandi yang disimpan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: TemaWarna.teksSekunder,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
