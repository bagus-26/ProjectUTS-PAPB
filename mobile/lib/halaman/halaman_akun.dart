import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../layanan/layanan_geocoding.dart';
import '../layanan/layanan_google.dart';
import '../layanan/layanan_lokasi.dart';
import '../layanan/sesi_auth.dart';
import '../model/pengguna.dart';
import '../model/profil_pelanggan.dart';
import '../pengelola/pengelola_auth.dart';
import '../pengelola/pengelola_keranjang.dart';
import '../pengelola/pengelola_notifikasi.dart';
import '../pengelola/pengelola_tema.dart';
import '../umum/galat_ui.dart';
import '../umum/notifikasi_atas.dart';
import '../umum/tema_warna.dart';
import '../widget/dialog_metode_pembayaran.dart';
import 'halaman_bantuan.dart';
import 'halaman_notifikasi.dart';
import 'halaman_promo.dart';
import 'halaman_login.dart';
import '../umum/bahasa.dart';

/// Tab Profil pelanggan, mengikuti rancangan `assets/images/profil.png`.
///
/// Menampilkan identitas, poin reward, voucher aktif, serta pintasan ke
/// alamat pengiriman, metode pembayaran, riwayat, promo, dan pusat bantuan.
class HalamanAkun extends StatefulWidget {
  final VoidCallback saatBukaRiwayat;

  const HalamanAkun({super.key, required this.saatBukaRiwayat});

  @override
  State<HalamanAkun> createState() => _HalamanAkunState();
}

class _HalamanAkunState extends State<HalamanAkun> {
  final LayananApi _api = LayananApi();

  ProfilPelanggan? _profil;
  Pengguna? _pengguna = SesiAuth.pengguna;
  String? _alamat;
  String? _galat;
  bool _memuat = true;
  bool _mengunggahFoto = false;
  String? _nomorKartuTersimpan;

  @override
  void initState() {
    super.initState();
    LayananLokasi.alamatPengirimanNotifier.addListener(
      _padaAlamatGlobalBerubah,
    );
    _muatProfil();
  }

  @override
  void dispose() {
    LayananLokasi.alamatPengirimanNotifier.removeListener(
      _padaAlamatGlobalBerubah,
    );
    super.dispose();
  }

  void _padaAlamatGlobalBerubah() {
    if (!mounted) return;
    final alamat = LayananLokasi.alamatPengirimanPilihan;
    if (_alamat != alamat) {
      setState(() => _alamat = alamat);
    }
  }

  Future<void> _muatProfil({bool tampilkanMemuat = true}) async {
    if (tampilkanMemuat) {
      setState(() {
        _memuat = true;
        _galat = null;
      });
    }

    try {
      final profil = await _api.ambilProfil();
      final pesanan = await _api.ambilDaftarPesanan();
      if (!mounted) return;

      final terakhir = pesanan.isEmpty ? null : pesanan.first;
      setState(() {
        _profil = profil;
        _pengguna = SesiAuth.pengguna;
        _alamat =
            LayananLokasi.alamatPengirimanPilihan ??
            terakhir?.alamatLengkap ??
            terakhir?.alamatPenerima;
        LayananLokasi.alamatPengirimanPilihan ??= _alamat;
        _memuat = false;
        _galat = null;
      });
    } on GalatApi catch (galat) {
      if (!mounted) return;
      setState(() {
        _galat = galat.pesan;
        _memuat = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _galat = 'Profil tidak dapat dimuat. Coba lagi.';
        _memuat = false;
      });
    }
  }

  /// Memilih foto dari galeri lalu mengunggahnya lewat `POST /api/profil/avatar`.
  Future<void> _gantiFotoProfil() async {
    if (_mengunggahFoto) return;

    final gambar = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 85,
    );
    if (gambar == null || !mounted) return;

    setState(() => _mengunggahFoto = true);
    try {
      final baru = await _api.unggahAvatar(gambar.path);
      if (!mounted) return;

      final pengguna = context.read<PengelolaAuth>().pengguna ?? SesiAuth.pengguna;
      if (pengguna != null) {
        await context.read<PengelolaAuth>().perbaruiPengguna(
          Pengguna(
            id: pengguna.id,
            nama: pengguna.nama,
            email: pengguna.email,
            phone: pengguna.phone,
            avatar: baru.avatar,
          ),
        );
      }
      if (!mounted) return;

      setState(() {
        _profil = baru;
        _pengguna = context.read<PengelolaAuth>().pengguna ?? SesiAuth.pengguna;
      });
      tampilkanNotifikasiAtas(
        'Foto Profil Diperbarui',
        'Foto baru berhasil disimpan.',
      );
    } on GalatApi catch (galat) {
      if (mounted) tampilkanGalat(context, galat);
    } catch (_) {
      if (mounted) {
        tampilkanGalat(
          context,
          GalatApi.umum('Foto gagal diunggah. Coba lagi.'),
        );
      }
    } finally {
      if (mounted) setState(() => _mengunggahFoto = false);
    }
  }

  /// Dialog ubah nama, nomor WhatsApp, dan email lewat `PATCH /api/profil`.
  Future<void> _ubahProfil() async {
    final profil = _profil;
    if (profil == null) return;

    final namaController = TextEditingController(text: profil.nama);
    final phoneController = TextEditingController(text: profil.phone ?? '');
    final emailController = TextEditingController(text: profil.email ?? '');
    String? galat;
    var menyimpan = false;
    var dialogAktif = true;

    final hasil = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => PopScope<bool>(
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) dialogAktif = false;
        },
        child: StatefulBuilder(
          builder: (context, ubahDialog) => AlertDialog(
            title: const Teks('Ubah Profil'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: namaController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: Bahasa.t('Nama lengkap'),
                      hintText: Bahasa.t('Contoh: Budi Santoso'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: Bahasa.t('Nomor WhatsApp'),
                      hintText: Bahasa.t('Contoh: 081234567890'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: Bahasa.t('Email'),
                      hintText: Bahasa.t('nama@email.com'),
                    ),
                  ),
                  if (galat != null) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Teks(
                        galat!,
                        style: const TextStyle(
                          color: TemaWarna.merahHabis,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: menyimpan
                    ? null
                    : () {
                        dialogAktif = false;
                        Navigator.of(dialogContext).pop(false);
                      },
                child: const Teks('Batal'),
              ),
              FilledButton(
                onPressed: menyimpan
                    ? null
                    : () async {
                        final nama = namaController.text.trim();
                        if (nama.length < 3) {
                          ubahDialog(() => galat = 'Nama minimal 3 karakter.');
                          return;
                        }

                        ubahDialog(() {
                          menyimpan = true;
                          galat = null;
                        });

                        try {
                          final baru = await _api.ubahProfil(
                            nama: nama,
                            phone: phoneController.text,
                            email: emailController.text,
                          );
                          if (!mounted) return;
                          if (!dialogAktif || !dialogContext.mounted) return;
                          dialogAktif = false;
                          setState(() => _profil = baru);
                          LayananLokasi.namaPenerimaPilihan = baru.nama;
                          Navigator.of(dialogContext).pop(true);
                        } on GalatApi catch (error) {
                          if (dialogAktif) {
                            ubahDialog(() {
                              menyimpan = false;
                              galat = error.pesan;
                            });
                          }
                        } catch (_) {
                          if (dialogAktif) {
                            ubahDialog(() {
                              menyimpan = false;
                              galat = 'Profil gagal disimpan. Coba lagi.';
                            });
                          }
                        }
                      },
                child: menyimpan
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Teks('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );

    namaController.dispose();
    phoneController.dispose();
    emailController.dispose();

    if (hasil == true && mounted) {
      _tampilkanPesan('Profil berhasil diperbarui.');
    }
  }

  /// Membuka pop-up Alamat Pengiriman yang memuat kolom alamat, tombol
  /// ambil lokasi otomatis, dan peta pemilih titik.
  Future<void> _pilihAlamat() async {
    final hasil = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => DialogAlamatPengiriman(
        alamatAwal: LayananLokasi.alamatPengirimanPilihan ?? _alamat ?? '',
      ),
    );

    if (hasil == null || !mounted) return;
    setState(() {
      _alamat = hasil;
      LayananLokasi.alamatPengirimanPilihan = hasil;
    });
  }

  Future<void> _tampilkanMetodePembayaran() async {
    try {
      final metode = await _api.ambilMetodePembayaran();
      if (!mounted) return;
      await tampilkanDialogMetodePembayaran(
        context: context,
        daftarMetode: metode,
        nomorKartuTersimpan: _nomorKartuTersimpan,
        onKartuDisimpan: (empatDigit) {
          if (mounted) {
            setState(() => _nomorKartuTersimpan = empatDigit);
          }
        },
      );
    } on GalatApi catch (galat) {
      _tampilkanPesan(galat.pesan);
    } catch (_) {
      _tampilkanPesan('Metode pembayaran tidak dapat dimuat.');
    }
  }

  Future<void> _bukaVerifikasiEmail() async {
    final profil = _profil;
    if (profil == null) return;

    final target = profil.email;
    if (target == null || target.trim().isEmpty) {
      _tampilkanPesan(
        'Isi alamat email melalui tombol Ubah Profil terlebih dahulu.',
      );
      return;
    }

    try {
      await _api.mintaKodeVerifikasi('email');
    } on GalatApi catch (g) {
      _tampilkanPesan(g.pesan);
      return;
    } catch (_) {
      _tampilkanPesan('Gagal mengirim kode verifikasi.');
      return;
    }

    if (!mounted) return;
    final kodeController = TextEditingController();
    bool sedangKonfirmasi = false;
    String? galatKode;

    final berhasil = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, perbarui) => AlertDialog(
          title: const Teks('Verifikasi Email'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Teks(
                'Masukkan kode OTP 6 digit yang dikirim ke '
                'email & kotak notifikasi akun untuk ${target.trim()}.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: kodeController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: Bahasa.t('Kode OTP (6 digit)'),
                  errorText: galatKode == null ? null : Bahasa.t(galatKode!),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: sedangKonfirmasi
                  ? null
                  : () => Navigator.of(ctx).pop(false),
              child: const Teks('Batal'),
            ),
            FilledButton(
              onPressed: sedangKonfirmasi
                  ? null
                  : () async {
                      final kode = kodeController.text.trim();
                      if (kode.length < 6) {
                        perbarui(() => galatKode = 'Kode harus 6 digit.');
                        return;
                      }
                      perbarui(() {
                        sedangKonfirmasi = true;
                        galatKode = null;
                      });
                      try {
                        await _api.konfirmasiVerifikasi(
                          saluran: 'email',
                          kode: kode,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } on GalatApi catch (g) {
                        perbarui(() {
                          sedangKonfirmasi = false;
                          galatKode = g.pesan;
                        });
                      } catch (_) {
                        perbarui(() {
                          sedangKonfirmasi = false;
                          galatKode = 'Gagal memverifikasi kode.';
                        });
                      }
                    },
              child: Teks(sedangKonfirmasi ? 'Memproses...' : 'Verifikasi'),
            ),
          ],
        ),
      ),
    );
    kodeController.dispose();

    if (berhasil == true && mounted) {
      await _muatProfil(tampilkanMemuat: false);
      _tampilkanPesan('Email berhasil diverifikasi.');
    }
  }

  Future<void> _bukaPromo() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (context) => const HalamanPromo()));
    if (mounted) await _muatProfil(tampilkanMemuat: false);
  }

  Future<void> _bukaBantuan() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (context) => const HalamanBantuan()));
    if (mounted) await _muatProfil(tampilkanMemuat: false);
  }

  Future<void> _bukaNotifikasi() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (context) => const HalamanNotifikasi()));
    if (mounted) await _muatProfil(tampilkanMemuat: false);
  }

  void _tampilkanPesan(String pesan) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Teks(pesan)));
  }

  Future<void> _keluar() async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Teks('Keluar dari akun?'),
        content: const Teks('Anda perlu masuk kembali untuk memesan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Teks('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Teks('Keluar'),
          ),
        ],
      ),
    );

    if (konfirmasi != true) return;

    LayananLokasi.alamatPengirimanPilihan = null;

    try {
      await _api.keluarAkun();
    } catch (_) {
      // Token lokal tetap dihapus walau server tidak terjangkau.
    }

    if (mounted) {
      await context.read<PengelolaAuth>().keluar();
      if (!mounted) return;
      context.read<PengelolaKeranjang>().kosongkan();
      context.read<PengelolaNotifikasi>().tandaiTerbaca();
    } else {
      await SesiAuth.hapus();
    }

    try {
      await LayananGoogle.keluar();
    } catch (_) {
      // Abaikan kegagalan sign-out Google; sesi aplikasi sudah berakhir.
    }

    if (!mounted) return;
    setState(() => _alamat = null);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HalamanLogin()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaWarna.latarHalaman(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Teks(
                      'Profil Saya',
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w800,
                        color: TemaWarna.teksJudul(context),
                      ),
                    ),
                  ),
                  _tombolLonceng(),
                ],
              ),
            ),
            Expanded(child: _bangunIsi()),
          ],
        ),
      ),
    );
  }

  Widget _tombolLonceng() {
    final jumlah = _profil?.notifikasiBelumDibaca ?? 0;

    return Material(
      color: TemaWarna.latarKartu(context),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: _bukaNotifikasi,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                Icons.notifications_none_rounded,
                size: 26,
                color: TemaWarna.teksJudul(context),
              ),
              if (jumlah > 0)
                Positioned(
                  top: -2,
                  right: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    constraints: const BoxConstraints(minWidth: 16),
                    decoration: BoxDecoration(
                      color: TemaWarna.merahHabis,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Teks(
                      jumlah > 9 ? '9+' : '$jumlah',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bangunIsi() {
    if (_memuat) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_galat != null || _profil == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Teks(
                _galat ?? 'Profil tidak tersedia.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: TemaWarna.cokelatPekat,
                ),
                onPressed: _muatProfil,
                child: const Teks('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final profil = _profil!;

    return RefreshIndicator(
      color: TemaWarna.cokelatKaramel,
      onRefresh: () => _muatProfil(tampilkanMemuat: false),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          _kartuIdentitas(profil),
          const SizedBox(height: 16),
          _kartuMenu(profil),
          const SizedBox(height: 18),
          _tombolKeluar(),
        ],
      ),
    );
  }

  Widget _kartuIdentitas(ProfilPelanggan profil) {
    final avatar = profil.avatar ?? _pengguna?.avatar;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: TemaWarna.garisBatas(context), width: 1.2),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: _mengunggahFoto ? null : _gantiFotoProfil,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: TemaWarna.latarChip(context),
                      backgroundImage: avatar?.isNotEmpty == true
                          ? NetworkImage(avatar!)
                          : null,
                      child: avatar?.isNotEmpty == true
                          ? null
                          : Icon(
                              Icons.person,
                              size: 36,
                              color: TemaWarna.aksenUtama(context),
                            ),
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: TemaWarna.cokelatUtama,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: TemaWarna.latarKartu(context),
                            width: 2,
                          ),
                        ),
                        child: _mengunggahFoto
                            ? const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.camera_alt_rounded,
                                size: 13,
                                color: Colors.white,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Teks(
                      profil.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: TemaWarna.teksJudul(context),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Teks(
                      profil.phone?.trim().isNotEmpty == true
                          ? '${profil.phone} • ${profil.email ?? ''}'
                          : (profil.email ?? 'Nomor WhatsApp belum diisi'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: TemaWarna.teksRedup(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _chipVerifikasi(
                          label: profil.emailTerverifikasi
                              ? 'Email Terverifikasi'
                              : 'Verifikasi Email',
                          terverifikasi: profil.emailTerverifikasi,
                          onTap: profil.emailTerverifikasi
                              ? null
                              : _bukaVerifikasiEmail,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: _ubahProfil,
                customBorder: const CircleBorder(),
                child: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: TemaWarna.garisBatas(context)),
                  ),
                  child: Icon(
                    Icons.edit_outlined,
                    size: 17,
                    color: TemaWarna.teksJudul(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: TemaWarna.latarInput(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TemaWarna.garisBatas(context)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: TemaWarna.cokelatPekat,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.confirmation_number_rounded,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Teks(
                              'Voucher Saya',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: TemaWarna.teksRedup(context),
                              ),
                            ),
                            Teks(
                              '${profil.voucherAktif} Voucher',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: TemaWarna.teksJudul(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 38,
                  color: TemaWarna.garisBatas(context),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: TemaWarna.latarAksenLembut(context),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.star_rounded,
                          size: 21,
                          color: TemaWarna.aksenHarga(context),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Teks(
                              'Poin Reward',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: TemaWarna.teksRedup(context),
                              ),
                            ),
                            Teks(
                              '${_formatAngka(profil.poin)} Pts',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: TemaWarna.teksJudul(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 40,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: TemaWarna.teksJudul(context),
                side: BorderSide(color: TemaWarna.aksenHarga(context)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _bukaPromo,
              child: const Teks(
                'Tukar Poin & Lihat Promo',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kartuMenu(ProfilPelanggan profil) {
    return Container(
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: TemaWarna.garisBatas(context), width: 1.2),
      ),
      child: Column(
        children: [
          _barisMenu(
            ikon: Icons.location_on_outlined,
            judul: 'Alamat Pengiriman',
            keterangan: _alamat?.trim().isNotEmpty == true
                ? _alamat!
                : 'Belum ada alamat tersimpan',
            saatDitekan: _pilihAlamat,
          ),
          _garis(),
          _barisMenu(
            ikon: Icons.credit_card_rounded,
            judul: 'Metode Pembayaran',
            keterangan: _nomorKartuTersimpan != null
                ? 'QRIS, E-Wallet, Virtual Account, Kartu •••• $_nomorKartuTersimpan'
                : 'QRIS, E-Wallet, Virtual Account, Kartu Kredit',
            saatDitekan: _tampilkanMetodePembayaran,
          ),
          _garis(),
          _barisMenu(
            ikon: Icons.receipt_long_outlined,
            judul: 'Riwayat Pesanan',
            keterangan: 'Daftar transaksi dan tagihan',
            saatDitekan: widget.saatBukaRiwayat,
          ),
          _garis(),
          _barisMenu(
            ikon: Icons.confirmation_number_outlined,
            judul: 'Voucher & Promo',
            keterangan: profil.voucherAktif > 0
                ? '${profil.voucherAktif} voucher siap dipakai'
                : 'Klaim kode atau tukar poin',
            lencana: profil.voucherAktif > 0 ? '${profil.voucherAktif}' : null,
            saatDitekan: _bukaPromo,
          ),
          _garis(),
          _barisMenu(
            ikon: Icons.support_agent_rounded,
            judul: 'Pusat Bantuan',
            keterangan: profil.pesanBelumDibaca > 0
                ? '${profil.pesanBelumDibaca} balasan CS belum dibaca'
                : 'Hubungi CS',
            lencana: profil.pesanBelumDibaca > 0
                ? '${profil.pesanBelumDibaca}'
                : null,
            saatDitekan: _bukaBantuan,
          ),
          _garis(),
          Consumer<PengelolaTema>(
            builder: (context, pengelolaTema, _) {
              final mode = pengelolaTema.mode;
              final ikon = switch (mode) {
                ThemeMode.system => Icons.brightness_auto_rounded,
                ThemeMode.dark => Icons.dark_mode_rounded,
                ThemeMode.light => Icons.light_mode_rounded,
              };
              final keterangan = switch (mode) {
                ThemeMode.system =>
                  'Mengikuti tema HP (${pengelolaTema.isGelap ? 'Gelap' : 'Terang'})',
                ThemeMode.dark => 'Gelap',
                ThemeMode.light => 'Terang',
              };
              return _barisMenu(
                ikon: ikon,
                judul: 'Tema Aplikasi',
                keterangan: keterangan,
                saatDitekan: _pilihTema,
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _pilihTema() async {
    final pengelolaTema = context.read<PengelolaTema>();
    final modeSekarang = pengelolaTema.mode;
    final modeTerpilih = await showModalBottomSheet<ThemeMode>(
      context: context,
      backgroundColor: TemaWarna.latarKartu(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: TemaWarna.garisBatas(sheetContext),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Teks(
                    'Tema Aplikasi',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: TemaWarna.teksJudul(sheetContext),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Teks(
                    'Pilih tampilan atau ikuti tema bawaan HP',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: TemaWarna.teksRedup(sheetContext),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _opsiTema(
                  sheetContext,
                  mode: ThemeMode.system,
                  terpilih: modeSekarang == ThemeMode.system,
                  ikon: Icons.brightness_auto_rounded,
                  judul: 'Ikuti Sistem',
                  keterangan: 'Otomatis mengikuti tema HP',
                ),
                _opsiTema(
                  sheetContext,
                  mode: ThemeMode.light,
                  terpilih: modeSekarang == ThemeMode.light,
                  ikon: Icons.light_mode_rounded,
                  judul: 'Terang',
                  keterangan: 'Selalu tampilan terang',
                ),
                _opsiTema(
                  sheetContext,
                  mode: ThemeMode.dark,
                  terpilih: modeSekarang == ThemeMode.dark,
                  ikon: Icons.dark_mode_rounded,
                  judul: 'Gelap',
                  keterangan: 'Selalu tampilan gelap',
                ),
              ],
            ),
          ),
        );
      },
    );
    if (modeTerpilih == null) return;
    await pengelolaTema.aturMode(modeTerpilih);
  }

  Widget _opsiTema(
    BuildContext context, {
    required ThemeMode mode,
    required bool terpilih,
    required IconData ikon,
    required String judul,
    required String keterangan,
  }) {
    final aksen = TemaWarna.aksenUtama(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: terpilih
            ? TemaWarna.latarAksenLembut(context)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context).pop(mode),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: terpilih ? aksen : TemaWarna.garisBatas(context),
                width: terpilih ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: terpilih
                        ? aksen.withAlpha(28)
                        : TemaWarna.latarInput(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    ikon,
                    size: 20,
                    color: terpilih ? aksen : TemaWarna.teksRedup(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Teks(
                        judul,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: TemaWarna.teksJudul(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Teks(
                        keterangan,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: TemaWarna.teksRedup(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  terpilih
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 22,
                  color: terpilih ? aksen : TemaWarna.teksRedup(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chipVerifikasi({
    required String label,
    required bool terverifikasi,
    VoidCallback? onTap,
  }) {
    final warna = terverifikasi ? TemaWarna.hijauBuka : TemaWarna.cokelatKaramel;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: warna.withAlpha(22),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: warna.withAlpha(80)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              terverifikasi
                  ? Icons.verified_rounded
                  : Icons.mark_email_unread_outlined,
              size: 12,
              color: warna,
            ),
            const SizedBox(width: 4),
            Teks(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: warna,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _garis() {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 64,
      endIndent: 16,
      color: TemaWarna.garisBatas(context),
    );
  }

  Widget _barisMenu({
    required IconData ikon,
    required String judul,
    required String keterangan,
    required VoidCallback saatDitekan,
    String? lencana,
  }) {
    return InkWell(
      onTap: saatDitekan,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: TemaWarna.latarAksenLembut(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(ikon, size: 21, color: TemaWarna.teksJudul(context)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Teks(
                    judul,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: TemaWarna.teksJudul(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Teks(
                    keterangan,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: TemaWarna.teksRedup(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (lencana != null)
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: TemaWarna.cokelatPekat,
                  shape: BoxShape.circle,
                ),
                child: Teks(
                  lencana,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              )
            else
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: TemaWarna.teksRedup(context),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tombolKeluar() {
    return SizedBox(
      height: 50,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          backgroundColor: TemaWarna.latarBadgeMerah(context),
          foregroundColor: TemaWarna.merahHabis,
          side: BorderSide(
            color: TemaWarna.isGelap(context)
                ? const Color(0xFF7A3535)
                : const Color(0xFFF3B6B6),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: _keluar,
        icon: const Icon(Icons.logout_rounded, size: 19),
        label: const Teks(
          'Keluar dari Akun',
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

String _formatAngka(int nilai) {
  final teks = nilai.abs().toString();
  final hasil = StringBuffer();

  for (var i = 0; i < teks.length; i++) {
    if (i > 0 && (teks.length - i) % 3 == 0) {
      hasil.write('.');
    }
    hasil.write(teks[i]);
  }

  return hasil.toString();
}

/// Pop-up "Alamat Pengiriman": kolom alamat, ambil lokasi otomatis, dan peta
/// pemilih titik. Alamat terpilih dikembalikan lewat `Navigator.pop`.
class DialogAlamatPengiriman extends StatefulWidget {
  final String alamatAwal;

  const DialogAlamatPengiriman({required this.alamatAwal, super.key});

  @override
  State<DialogAlamatPengiriman> createState() =>
      DialogAlamatPengirimanState();
}

class DialogAlamatPengirimanState extends State<DialogAlamatPengiriman> {
  final LayananGeocoding _geocoding = const LayananGeocoding();
  final MapController _mapController = MapController();
  final ValueNotifier<String> _statusPeta = ValueNotifier<String>(
    'Ketik alamat, ambil lokasi otomatis, atau ketuk peta untuk memilih titik.',
  );

  late final TextEditingController _controller;
  bool _sedangAmbilLokasi = false;
  bool _petaSiap = false;
  LatLng? _titikPeta;
  LatLng? _targetPeta;
  Timer? _jedaGeocoding;
  int _urutanGeocoding = 0;
  String? _galat;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.alamatAwal);

    final awal = widget.alamatAwal.trim();
    if (awal.length >= 10) {
      unawaited(_cariAlamatDiPeta(awal, ++_urutanGeocoding));
    }
  }

  @override
  void dispose() {
    _jedaGeocoding?.cancel();
    _controller.dispose();
    _statusPeta.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _saatAlamatDiubah(String nilai) {
    if (_galat != null) setState(() => _galat = null);

    final alamat = nilai.trim();
    _jedaGeocoding?.cancel();
    final urutan = ++_urutanGeocoding;
    if (alamat.length < 10) {
      _statusPeta.value = 'Tulis alamat lengkap agar peta dapat mengikuti.';
      return;
    }
    _jedaGeocoding = Timer(const Duration(milliseconds: 900), () {
      unawaited(_cariAlamatDiPeta(alamat, urutan));
    });
  }

  Future<void> _cariAlamatDiPeta(String alamat, int urutan) async {
    _statusPeta.value = 'Mencari alamat di peta...';
    final hasil = await _geocoding.cariAlamat(alamat);
    if (!mounted || urutan != _urutanGeocoding) return;
    if (hasil == null) {
      _statusPeta.value =
          'Alamat belum ditemukan atau layanan alamat tidak terjangkau.';
      return;
    }

    final titik = LatLng(hasil.lintang, hasil.bujur);
    setState(() => _titikPeta = titik);
    _geserPetaKe(titik);
    _statusPeta.value = 'Peta menampilkan: ${hasil.alamat}';
  }

  Future<void> _ambilLokasiPerangkat() async {
    if (_sedangAmbilLokasi) return;

    _jedaGeocoding?.cancel();
    final urutan = ++_urutanGeocoding;
    setState(() {
      _sedangAmbilLokasi = true;
      _galat = null;
    });
    _statusPeta.value = 'Mengambil lokasi perangkat...';

    try {
      final posisi = await const LayananLokasi().ambilPosisiSaatIni();
      if (!mounted || urutan != _urutanGeocoding) return;

      final titik = LatLng(posisi.latitude, posisi.longitude);
      setState(() => _titikPeta = titik);
      _geserPetaKe(titik);
      _statusPeta.value = 'Mencari alamat dari lokasi perangkat...';

      final hasil = await _geocoding.balikArah(
        lintang: titik.latitude,
        bujur: titik.longitude,
      );
      if (!mounted || urutan != _urutanGeocoding) return;

      final alamat =
          hasil?.alamat ??
          'Lokasi perangkat: ${titik.latitude.toStringAsFixed(6)}, '
              '${titik.longitude.toStringAsFixed(6)}';
      _controller.text = alamat;
      _statusPeta.value = hasil == null
          ? 'Alamat tidak ditemukan; koordinat perangkat ditampilkan.'
          : 'Alamat diambil dari lokasi perangkat';
    } on LayananLokasiException catch (error) {
      if (mounted) _statusPeta.value = error.pesan;
    } catch (error) {
      if (mounted) {
        _statusPeta.value = 'Lokasi gagal diambil ($error). Coba lagi.';
      }
    } finally {
      if (mounted) setState(() => _sedangAmbilLokasi = false);
    }
  }

  Future<void> _saatPetaDiklik(LatLng titik) async {
    _jedaGeocoding?.cancel();
    final urutan = ++_urutanGeocoding;
    setState(() => _titikPeta = titik);
    _statusPeta.value = 'Membaca alamat titik yang dipilih...';

    final hasil = await _geocoding.balikArah(
      lintang: titik.latitude,
      bujur: titik.longitude,
    );
    if (!mounted || urutan != _urutanGeocoding) return;
    if (hasil == null) {
      _statusPeta.value =
          'Alamat titik belum terbaca. Coba lagi atau tulis manual.';
      return;
    }

    _controller.text = hasil.alamat;
    _statusPeta.value = 'Alamat dari titik yang dipilih di peta';
  }

  void _geserPetaKe(LatLng titik) {
    if (!_petaSiap) {
      _targetPeta = titik;
      return;
    }
    try {
      _mapController.move(titik, 16);
    } catch (_) {
      _targetPeta = titik;
    }
  }

  void _simpan() {
    final alamat = _controller.text.trim();
    if (alamat.isEmpty) {
      setState(() => _galat = 'Alamat pengiriman wajib diisi.');
      return;
    }
    Navigator.of(context).pop(alamat);
  }

  @override
  Widget build(BuildContext context) {
    final tinggiMaks = MediaQuery.sizeOf(context).height * 0.82;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: tinggiMaks),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Teks(
                      'Alamat Pengiriman',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: TemaWarna.teksJudul(context),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    tooltip: Bahasa.t('Tutup'),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _controller,
                      minLines: 2,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: _saatAlamatDiubah,
                      decoration: InputDecoration(
                        labelText: Bahasa.t('Alamat pengiriman'),
                        hintText: Bahasa.t('Lengkapi jalan, nomor rumah, dan patokan'),
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _sedangAmbilLokasi
                          ? null
                          : _ambilLokasiPerangkat,
                      icon: _sedangAmbilLokasi
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded),
                      label: Teks(
                        _sedangAmbilLokasi
                            ? 'Mengambil lokasi...'
                            : 'Ambil lokasi otomatis',
                      ),
                    ),
                    const SizedBox(height: 10),
                    ValueListenableBuilder<String>(
                      valueListenable: _statusPeta,
                      builder: (context, teks, _) => Teks(
                        teks,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: TemaWarna.teksRedup(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 200,
                        child: FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                            initialCenter: const LatLng(-7.9912, 112.6208),
                            initialZoom: 14,
                            onTap: (_, titik) => _saatPetaDiklik(titik),
                            onMapReady: () {
                              _petaSiap = true;
                              final target = _targetPeta;
                              if (target != null) _geserPetaKe(target);
                            },
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              fallbackUrl:
                                  'https://a.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.example.makanyuk',
                            ),
                            if (_titikPeta != null)
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: _titikPeta!,
                                    width: 44,
                                    height: 44,
                                    alignment: Alignment.topCenter,
                                    child: Icon(
                                      Icons.location_pin,
                                      size: 44,
                                      color: Colors.red.shade700,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (_galat != null) ...[
                      const SizedBox(height: 10),
                      Teks(
                        _galat!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: TemaWarna.merahHabis,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Teks('Batal'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: TemaWarna.cokelatPekat,
                    ),
                    onPressed: _simpan,
                    child: const Teks('Gunakan alamat'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
