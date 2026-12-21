import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../layanan/layanan_geocoding.dart';
import '../layanan/layanan_lokasi.dart';
import '../model/info_toko.dart';
import '../model/isi_keranjang.dart';
import '../model/katalog_promo.dart';
import '../model/kurir.dart';
import '../model/metode_pembayaran.dart';
import '../model/pesanan.dart';
import '../model/ringkasan_keranjang.dart';
import '../model/voucher_pelanggan.dart';
import '../pengelola/pengelola_keranjang.dart';
import '../umum/keadaan_muat.dart';
import '../umum/tema_warna.dart';
import '../umum/format_rupiah.dart';
import '../umum/galat_ui.dart';
import '../umum/notifikasi_atas.dart';
import '../widget/popup_metode_pembayaran.dart';
import '../widget/peta_lokasi.dart';
import '../widget/tampilan_galat.dart';
import '../widget/tampilan_kosong.dart';
import '../widget/tampilan_muat.dart';
import '../widget/tombol_utama.dart';
import 'halaman_detail_pesanan.dart';
import 'halaman_promo.dart';
import '../umum/bahasa.dart';

/// Halaman Checkout (Kelompok 1: MakanYuk!)
///
/// Mengikuti PRD 7.1 & A5-03:
/// * `GET /kurir`, `GET /metode-pembayaran`, `GET /keranjang?kurir_id=`
///   (subtotal, ongkir, dan total **dihitung server** — D-06),
/// * `POST /checkout` dengan header `X-Kunci-Idempoten` (PRD 7.4),
/// * 422 tampil per kolom di bawah formulir, 409 tampil inline,
/// * aturan jam buka **hanya** diputuskan server (409 `toko_tutup`),
///   tidak pernah diblokir dari Flutter (K1),
/// * 201 → `pushReplacement` ke Rincian Pesanan.
class HalamanCheckout extends StatefulWidget {
  const HalamanCheckout({super.key});

  @override
  State<HalamanCheckout> createState() => _HalamanCheckoutState();
}

class _HalamanCheckoutState extends State<HalamanCheckout> {
  final LayananApi _layanan = LayananApi();
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();
  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _streetController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  /// Label alamat ala Shopee: Rumah, Kantor, Kampus, atau Lainnya.
  String _labelAlamat = 'Rumah';

  /// Koordinat opsional dari tombol "Gunakan lokasi saya".
  double? _latitude;
  double? _longitude;

  /// Voucher aktif milik pelanggan (`GET /promos`) untuk pemilih di checkout.
  List<VoucherPelanggan> _voucherAktif = [];
  int? _voucherTerpilihId;

  /// Kunci idempoten dibuat **sekali per kunjungan** halaman (PRD 7.4).
  /// Tombol coba lagi setelah galat sambungan/timeout memakai kunci yang sama,
  /// sehingga retry tidak pernah membuat pesanan ganda.
  final String _kunciIdempoten = const Uuid().v4();

  // Empat keadaan layar eksplisit (PRD 7.2)
  KeadaanMuat _keadaan = KeadaanMuat.memuat;
  GalatApi? _galat;

  List<Kurir> _daftarKurir = [];
  List<MetodePembayaran> _daftarMetode = [];
  InfoToko? _infoToko;

  /// Isi keranjang + `ringkasan` (subtotal, ongkir, total) dari server.
  IsiKeranjang? _keranjang;

  int? _kurirTerpilihId;
  String? _metodeTerpilih;

  bool _sedangKirim = false;
  bool _sedangAmbilLokasi = false;
  final MapController _mapController = MapController();
  final ValueNotifier<String> _statusLokasi = ValueNotifier<String>(
    'Peta lokasi pengiriman',
  );
  final LayananGeocoding _geocoding = const LayananGeocoding();
  Timer? _jedaGeocoding;
  Timer? _jedaOngkir;
  int _urutanGeocoding = 0;
  int _urutanOngkir = 0;
  bool _petaSiap = false;
  LatLng? _titikPeta;
  LatLng? _targetPeta;
  List<LatLng> _rutePeta = const [];
  int _urutanRute = 0;
  bool _sedangSegarkanRingkasan = false;

  /// Pesan galat 422 per kolom (PRD 7.3) untuk ditampilkan di bawah input.
  Map<String, String> _galatPerKolom = {};

  @override
  void initState() {
    super.initState();
    LayananLokasi.alamatPengirimanNotifier.addListener(
      _padaAlamatGlobalBerubah,
    );
    LayananLokasi.namaPenerimaNotifier.addListener(_padaNamaGlobalBerubah);
    _muatDataAwal();
  }

  @override
  void dispose() {
    LayananLokasi.alamatPengirimanNotifier.removeListener(
      _padaAlamatGlobalBerubah,
    );
    LayananLokasi.namaPenerimaNotifier.removeListener(_padaNamaGlobalBerubah);
    _jedaGeocoding?.cancel();
    _jedaOngkir?.cancel();
    _namaController.dispose();
    _phoneController.dispose();
    _streetController.dispose();
    _noteController.dispose();
    _statusLokasi.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _padaAlamatGlobalBerubah() {
    if (!mounted) return;
    final alamat = LayananLokasi.alamatPengirimanPilihan;
    final alamatTerkini = alamat ?? '';
    if (_streetController.text == alamatTerkini) return;
    setState(() {
      _streetController.text = alamatTerkini;
      _latitude = null;
      _longitude = null;
      _titikPeta = null;
      _rutePeta = const [];
    });
    _urutanRute++;
    if (alamatTerkini.trim().length >= 10) {
      _jedaGeocoding?.cancel();
      final urutan = ++_urutanGeocoding;
      unawaited(_cariAlamatDiPeta(alamatTerkini.trim(), urutan));
    }
  }

  void _padaNamaGlobalBerubah() {
    if (!mounted) return;
    final nama = LayananLokasi.namaPenerimaPilihan;
    if (nama != null && _namaController.text != nama) {
      setState(() => _namaController.text = nama);
    }
  }

  /// Memuat `GET /kurir`, `GET /metode-pembayaran`, lalu
  /// `GET /keranjang?kurir_id=` untuk ringkasan dari server.
  Future<void> _muatDataAwal() async {
    setState(() {
      _keadaan = KeadaanMuat.memuat;
      _galat = null;
      _galatPerKolom = {};
    });

    try {
      final riwayat = await _layanan.ambilDaftarPesanan();

      String? streetAwal;
      double? latAwal = _latitude;
      double? lngAwal = _longitude;
      if (riwayat.isNotEmpty) {
        final pesananTerakhir = riwayat.first;
        latAwal ??= pesananTerakhir.latitude;
        lngAwal ??= pesananTerakhir.longitude;
        streetAwal = LayananLokasi.alamatPengirimanPilihan ??
            pesananTerakhir.streetAddress ??
            pesananTerakhir.alamatPenerima;
      } else {
        streetAwal = LayananLokasi.alamatPengirimanPilihan;
      }

      final kurir = await _layanan.ambilKurir(
        latitude: latAwal,
        longitude: lngAwal,
        tujuan: streetAwal,
      );
      final metode = await _layanan.ambilMetodePembayaran();

      InfoToko? infoToko;
      try {
        infoToko = await _layanan.ambilInfoToko();
      } catch (_) {
        infoToko = null;
      }

      // Voucher bersifat opsional: kegagalan memuat promo tidak boleh
      // menghalangi pelanggan menyelesaikan checkout.
      KatalogPromo? katalog;
      try {
        katalog = await _layanan.ambilKatalogPromo();
      } catch (_) {
        katalog = null;
      }

      if (!mounted) return;

      setState(() {
        final alamatPilihan = LayananLokasi.alamatPengirimanPilihan;

        if (riwayat.isNotEmpty) {
          final pesananTerakhir = riwayat.first;

          if (_namaController.text.isEmpty) {
            _namaController.text = pesananTerakhir.namaPenerima;
          }
          if (_phoneController.text.isEmpty) {
            _phoneController.text = pesananTerakhir.phone ?? '';
          }
          if (_streetController.text.isEmpty) {
            _streetController.text =
                alamatPilihan ??
                pesananTerakhir.streetAddress ??
                pesananTerakhir.alamatPenerima;
          }

          final labelTerakhir = pesananTerakhir.label?.trim();
          if (labelTerakhir != null &&
              const [
                'Rumah',
                'Kantor',
                'Kampus',
                'Lainnya',
              ].contains(labelTerakhir)) {
            _labelAlamat = labelTerakhir;
          }

          _latitude ??= pesananTerakhir.latitude;
          _longitude ??= pesananTerakhir.longitude;
        } else if (_streetController.text.isEmpty && alamatPilihan != null) {
          _streetController.text = alamatPilihan;
        } else if (_streetController.text.isEmpty && streetAwal != null) {
          _streetController.text = streetAwal;
        }

        if (_namaController.text.isNotEmpty) {
          LayananLokasi.namaPenerimaPilihan ??= _namaController.text;
        }
        if (_streetController.text.isNotEmpty) {
          LayananLokasi.alamatPengirimanPilihan ??= _streetController.text;
        }

        _voucherAktif = katalog?.voucherAktif ?? [];
        if (_voucherTerpilihId != null &&
            !_voucherAktif.any((item) => item.id == _voucherTerpilihId)) {
          _voucherTerpilihId = null;
        }

        _daftarKurir = kurir.where((item) => item.aktif).toList();
        _daftarMetode = metode.where((item) => item.aktif).toList();
        _infoToko = infoToko;
        final kurirTersedia = _daftarKurir.where((item) => item.tersedia).toList();
        if (kurirTersedia.isNotEmpty) {
          final disarankan = kurirTersedia
              .where((item) => item.disarankan)
              .firstOrNull;
          final pilihanLamaValid = _kurirTerpilihId != null &&
              kurirTersedia.any((item) => item.id == _kurirTerpilihId);
          _kurirTerpilihId =
              disarankan?.id ??
              (pilihanLamaValid ? _kurirTerpilihId : null) ??
              kurirTersedia.first.id;
        } else {
          _kurirTerpilihId = null;
        }
        if (_metodeTerpilih == null && _daftarMetode.isNotEmpty) {
          _metodeTerpilih = _daftarMetode.first.kode;
        }
      });

      final isi = await _layanan.ambilKeranjang(
        kurirId: _kurirTerpilihId,
        tujuan: _tujuanOngkir,
        latitude: _latitude,
        longitude: _longitude,
      );
      if (!mounted) return;

      setState(() {
        _keranjang = isi;
        _keadaan = isi.kosong ? KeadaanMuat.kosong : KeadaanMuat.berhasil;
        if (_latitude != null && _longitude != null) {
          _titikPeta = LatLng(_latitude!, _longitude!);
        }
      });
      if (_latitude != null && _longitude != null) {
        _geserPetaKe(LatLng(_latitude!, _longitude!));
        unawaited(_segarkanRutePeta());
      } else {
        final alamatAwal = _streetController.text.trim();
        if (alamatAwal.length >= 10) {
          final urutan = ++_urutanGeocoding;
          unawaited(_cariAlamatDiPeta(alamatAwal, urutan));
        }
      }
    } on GalatApi catch (g) {
      if (!mounted) return;
      setState(() {
        _galat = g;
        _keadaan = KeadaanMuat.galat;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _galat = GalatApi.umum();
        _keadaan = KeadaanMuat.galat;
      });
    }
  }

  /// Memuat ulang tarif kurir & ringkasan berdasarkan koordinat atau tujuan.
  Future<void> _segarkanRingkasan({
    bool muatUlangKurir = false,
    bool pilihKurirSesuaiJarak = false,
  }) async {
    if (_kurirTerpilihId == null && !muatUlangKurir) return;

    // Hanya hasil permintaan terbaru yang boleh menimpa ringkasan; ketikan
    // cepat dapat membuat dua permintaan berjalan bersamaan.
    final urutan = ++_urutanOngkir;
    setState(() => _sedangSegarkanRingkasan = true);
    try {
      var daftarKurirBaru = _daftarKurir;
      var kurirIdDipakai = _kurirTerpilihId;
      if (muatUlangKurir) {
        final kurir = await _layanan.ambilKurir(
          latitude: _latitude,
          longitude: _longitude,
          tujuan: _tujuanOngkir,
        );
        if (!mounted || urutan != _urutanOngkir) return;
        daftarKurirBaru = kurir.where((item) => item.aktif).toList();
        final kurirTersedia =
            daftarKurirBaru.where((item) => item.tersedia).toList();
        if (kurirTersedia.isNotEmpty) {
          final disarankan = kurirTersedia
              .where((item) => item.disarankan)
              .firstOrNull;
          final pilihanLamaTersedia = kurirIdDipakai != null &&
              kurirTersedia.any((item) => item.id == kurirIdDipakai);
          if (pilihKurirSesuaiJarak && disarankan != null) {
            kurirIdDipakai = disarankan.id;
          } else if (!pilihanLamaTersedia) {
            kurirIdDipakai = disarankan?.id ?? kurirTersedia.first.id;
          }
        } else {
          kurirIdDipakai = null;
        }
      }

      if (kurirIdDipakai == null) {
        if (!mounted || urutan != _urutanOngkir) return;
        setState(() {
          _daftarKurir = daftarKurirBaru;
          _kurirTerpilihId = null;
        });
        unawaited(_segarkanRutePeta());
        return;
      }

      final isi = await _layanan.ambilKeranjang(
        kurirId: kurirIdDipakai,
        tujuan: _tujuanOngkir,
        latitude: _latitude,
        longitude: _longitude,
      );
      if (!mounted || urutan != _urutanOngkir) return;
      setState(() {
        _daftarKurir = daftarKurirBaru;
        _kurirTerpilihId = kurirIdDipakai;
        _keranjang = isi;
      });
      unawaited(_segarkanRutePeta());
    } on GalatApi catch (g) {
      if (mounted && urutan == _urutanOngkir) tampilkanGalat(context, g);
    } catch (_) {
      if (mounted && urutan == _urutanOngkir) {
        tampilkanGalat(context, GalatApi.umum());
      }
    } finally {
      if (mounted && urutan == _urutanOngkir) {
        setState(() => _sedangSegarkanRingkasan = false);
      }
    }
  }

  void _pilihKurir(Kurir kurir) {
    if (!kurir.tersedia || _kurirTerpilihId == kurir.id) return;
    setState(() => _kurirTerpilihId = kurir.id);
    _segarkanRingkasan();
    unawaited(_segarkanRutePeta());
  }

  String get _tujuanOngkir => _streetController.text.trim();

  void _jadwalkanOngkir() {
    _jedaOngkir?.cancel();
    _jedaOngkir = Timer(const Duration(milliseconds: 900), () {
      if (!mounted || _tujuanOngkir.length < 4) return;
      _segarkanRingkasan(muatUlangKurir: true, pilihKurirSesuaiJarak: true);
    });
  }

  Future<void> _ambilLokasi() async {
    if (_sedangAmbilLokasi) return;
    _jedaGeocoding?.cancel();
    final urutan = ++_urutanGeocoding;
    setState(() => _sedangAmbilLokasi = true);
    _statusLokasi.value = 'Mengambil lokasi perangkat...';

    try {
      final posisi = await const LayananLokasi().ambilPosisiSaatIni();
      if (!mounted || urutan != _urutanGeocoding) return;

      final titik = LatLng(posisi.latitude, posisi.longitude);
      setState(() {
        _titikPeta = titik;
        _latitude = titik.latitude;
        _longitude = titik.longitude;
      });
      _geserPetaKe(titik);
      unawaited(_segarkanRutePeta());
      _statusLokasi.value = 'Mencari alamat dari lokasi perangkat...';

      final hasil = await _geocoding.balikArah(
        lintang: titik.latitude,
        bujur: titik.longitude,
      );
      if (!mounted || urutan != _urutanGeocoding) return;

      final alamat =
          hasil?.alamat ??
          'Lokasi perangkat: ${titik.latitude.toStringAsFixed(6)}, '
              '${titik.longitude.toStringAsFixed(6)}';
      setState(() {
        _streetController.text = alamat;
        LayananLokasi.alamatPengirimanPilihan = alamat;
      });
      _statusLokasi.value = hasil == null
          ? 'Alamat tidak ditemukan; koordinat perangkat ditampilkan.'
          : 'Alamat diambil dari lokasi perangkat';
      _bersihkanGalatKolom();
      unawaited(
        _segarkanRingkasan(muatUlangKurir: true, pilihKurirSesuaiJarak: true),
      );
    } on LayananLokasiException catch (galat) {
      if (mounted) {
        _statusLokasi.value = galat.pesan;
        tampilkanGalat(context, GalatApi.umum(galat.pesan));
      }
    } catch (error) {
      if (mounted) {
        final pesan = 'Lokasi gagal diambil ($error). Coba lagi.';
        _statusLokasi.value = pesan;
        tampilkanGalat(context, GalatApi.umum(pesan));
      }
    } finally {
      if (mounted) setState(() => _sedangAmbilLokasi = false);
    }
  }

  void _saatNamaDiubah(String nilai) {
    _bersihkanGalatKolom();
    final nama = nilai.trim();
    LayananLokasi.namaPenerimaPilihan = nama.isEmpty ? null : nama;
  }

  void _saatAlamatDiubah(String nilai) {
    _bersihkanGalatKolom();
    final alamat = nilai.trim();
    LayananLokasi.alamatPengirimanPilihan = alamat.isEmpty ? null : alamat;
    setState(() {
      _latitude = null;
      _longitude = null;
      _titikPeta = null;
      _rutePeta = const [];
    });
    _urutanRute++;
    _jedaGeocoding?.cancel();
    final urutan = ++_urutanGeocoding;
    if (alamat.length < 10) {
      _statusLokasi.value = 'Tulis alamat lengkap agar peta dapat mengikuti.';
      return;
    }
    _jedaGeocoding = Timer(const Duration(milliseconds: 900), () {
      unawaited(_cariAlamatDiPeta(alamat, urutan));
    });
    _jadwalkanOngkir();
  }

  Future<void> _cariAlamatDiPeta(String alamat, int urutan) async {
    _statusLokasi.value = 'Mencari alamat di peta...';
    final hasil = await _geocoding.cariAlamat(alamat);
    if (!mounted || urutan != _urutanGeocoding) return;
    if (hasil == null) {
      _statusLokasi.value =
          'Alamat belum ditemukan atau layanan alamat tidak terjangkau.';
      return;
    }
    final titik = LatLng(hasil.lintang, hasil.bujur);
    setState(() {
      _titikPeta = titik;
      _latitude = titik.latitude;
      _longitude = titik.longitude;
    });
    _geserPetaKe(titik);
    unawaited(_segarkanRutePeta());
    _statusLokasi.value = 'Peta menampilkan: ${hasil.alamat}';
    unawaited(
      _segarkanRingkasan(muatUlangKurir: true, pilihKurirSesuaiJarak: true),
    );
  }

  Future<void> _saatPetaDiklik(LatLng titik) async {
    _jedaGeocoding?.cancel();
    final urutan = ++_urutanGeocoding;
    setState(() {
      _titikPeta = titik;
      _latitude = titik.latitude;
      _longitude = titik.longitude;
    });
    _statusLokasi.value = 'Membaca alamat titik yang dipilih...';
    unawaited(_segarkanRutePeta());

    final hasil = await _geocoding.balikArah(
      lintang: titik.latitude,
      bujur: titik.longitude,
    );
    if (!mounted || urutan != _urutanGeocoding) return;
    if (hasil == null) {
      _statusLokasi.value =
          'Alamat titik belum terbaca. Coba lagi atau tulis manual.';
      return;
    }
    setState(() {
      _streetController.text = hasil.alamat;
      LayananLokasi.alamatPengirimanPilihan = hasil.alamat;
    });
    _bersihkanGalatKolom();
    _statusLokasi.value = 'Alamat dari titik yang dipilih di peta';
    unawaited(
      _segarkanRingkasan(muatUlangKurir: true, pilihKurirSesuaiJarak: true),
    );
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

  /// Memuat polyline rute jalan dari patokan kurir terpilih ke titik tujuan.
  Future<void> _segarkanRutePeta() async {
    final tujuan = _titikPeta;
    final urutan = ++_urutanRute;
    if (tujuan == null) {
      if (_rutePeta.isNotEmpty && mounted) {
        setState(() => _rutePeta = const []);
      }
      return;
    }

    final asal = _patokanKurirTerpilih;
    if (mounted) {
      setState(() => _rutePeta = [asal, tujuan]);
    }

    try {
      final titik = await _layanan.ambilRute(
        asalLintang: asal.latitude,
        asalBujur: asal.longitude,
        tujuanLintang: tujuan.latitude,
        tujuanBujur: tujuan.longitude,
      );
      if (!mounted || urutan != _urutanRute || titik.isEmpty) return;
      final rute = titik
          .map((item) => LatLng(item.lintang, item.bujur))
          .toList();
      setState(() => _rutePeta = rute);
      if (_petaSiap && rute.length >= 2) {
        try {
          _mapController.fitCamera(
            CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(rute),
              padding: const EdgeInsets.all(28),
              maxZoom: 16,
            ),
          );
        } catch (_) {
          // Peta tetap menampilkan rute meski kamera belum siap digeser.
        }
      }
    } catch (_) {
      // Garis lurus sementara tetap ditampilkan bila layanan rute gagal.
    }
  }

  /// `POST /api/checkout` + `X-Kunci-Idempoten` (PRD 7.4).
  Future<void> _buatPesanan() async {
    if (_sedangKirim) return;

    if (!(_kunciForm.currentState?.validate() ?? false)) return;

    final kurirTerpilih = _daftarKurir
        .where((k) => k.id == _kurirTerpilihId && k.tersedia)
        .firstOrNull;
    if (kurirTerpilih == null || _metodeTerpilih == null) {
      tampilkanGalat(
        context,
        GalatApi.umum('Pilih kurir yang tersedia dan metode pembayaran dulu.'),
      );
      return;
    }

    // Flag diset SEBELUM await agar satu ketukan tidak menjadi dua pesanan.
    setState(() {
      _sedangKirim = true;
      _galatPerKolom = {};
    });

    try {
      final nama = _namaController.text.trim();
      final phone = _phoneController.text.trim();
      final street = _streetController.text.trim();
      final catatan = _noteController.text.trim();

      final Pesanan pesanan = await _layanan.buatCheckout(
        namaPenerima: nama,
        alamatPenerima: street,
        kurirId: _kurirTerpilihId!,
        metodePembayaran: _metodeTerpilih!,
        kunciIdempoten: _kunciIdempoten,
        phone: phone,
        streetAddress: street,
        detailNote: catatan,
        label: _labelAlamat,
        latitude: _latitude,
        longitude: _longitude,
        voucherId: _voucherTerpilihId,
      );

      if (!mounted) return;
      context.read<PengelolaKeranjang>().kosongkan();
      LayananLokasi.alamatPengirimanPilihan = street;
      LayananLokasi.namaPenerimaPilihan = nama;

      // 201 → Rincian Pesanan dengan tumpukan dibersihkan (PRD 7.1)
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => HalamanDetailPesanan(pesananId: pesanan.id),
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        tampilkanNotifikasiAtas(
          'Pesanan Berhasil Dibuat',
          pesanan.peringatanPembayaran ??
              '${pesanan.nomorPesanan} • ${formatRupiah(pesanan.total)}. '
                  'Selesaikan pembayaran untuk mulai diproses.',
        );
      });
    } on GalatApi catch (g) {
      if (!mounted) return;
      _tanganiGalatKirim(g);
    } catch (_) {
      tampilkanGalat(context, GalatApi.umum());
    } finally {
      if (mounted) setState(() => _sedangKirim = false);
    }
  }

  /// Memetakan galat `POST /checkout` ke tampilan yang sesuai (PRD 7.3):
  /// 422 → pesan per kolom di bawah input; 409 → pesan server inline.
  void _tanganiGalatKirim(GalatApi g) {
    if (g.jenis == JenisGalat.validasi && g.errors != null) {
      setState(() {
        _galatPerKolom = g.errors!.map(
          (kolom, pesan) => MapEntry(kolom, pesan.join('\n')),
        );
      });
    }
    tampilkanGalat(context, g);
  }

  void _kembaliKeKatalog() {
    // Keranjang kosong → kembali ke katalog dengan tumpukan dibersihkan
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaWarna.latarHalaman(context),
      appBar: AppBar(
        backgroundColor: TemaWarna.latarHalaman(context),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Teks(
          'Checkout',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: TemaWarna.teksIsi(context),
          ),
        ),
        centerTitle: true,
      ),
      body: _bangunIsi(),
      bottomNavigationBar: _keadaan == KeadaanMuat.berhasil
          ? _bangunBilahBawah()
          : null,
    );
  }

  Widget _bangunIsi() {
    switch (_keadaan) {
      case KeadaanMuat.memuat:
        return const TampilanMuat(pesan: 'Menyiapkan halaman checkout...');

      case KeadaanMuat.galat:
        return TampilanGalat(galat: _galat, saatCobaLagi: _muatDataAwal);

      case KeadaanMuat.kosong:
        return TampilanKosong(
          ikon: Icons.shopping_bag_outlined,
          judul: 'Keranjang Belanja Kosong',
          pesan: 'Tidak ada menu yang bisa dicheckout. Pilih menu dulu sebelum memesan.',
          teksAksi: 'Pilih Menu Sekarang',
          saatAksiDitekan: _kembaliKeKatalog,
        );

      case KeadaanMuat.berhasil:
        return _bangunFormulir();
    }
  }

  Widget _bangunFormulir() {
    final isi = _keranjang!;
    final ringkasan = isi.ringkasan;

    return Form(
      key: _kunciForm,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          // 1. Kartu jam operasional (informasi; keputusan tetap di server)
          _kartuJamOperasional(),

          const SizedBox(height: 14),

          // 2. Alamat pengiriman (Form + validator berbahasa Indonesia)
          _kartuAlamat(),

          const SizedBox(height: 14),

          // 3. Pemilih kurir dari GET /kurir
          _kartuKurir(),

          const SizedBox(height: 14),

          // 4. Voucher aktif milik pelanggan (opsional)
          _kartuVoucher(),

          const SizedBox(height: 14),

          // 5. Metode pembayaran lewat popup katalog kanal
          _kartuMetodePembayaran(),

          const SizedBox(height: 14),

          // 6. Isi keranjang (data server)
          _kartuItem(isi),

          const SizedBox(height: 14),

          // 7. Rincian pembayaran dari `ringkasan` server
          _kartuRincian(ringkasan),
        ],
      ),
    );
  }

  Widget _kartuJamOperasional() {
    final info = _infoToko;
    final bool buka = info?.buka ?? true;
    final Color warnaBadge = buka ? TemaWarna.hijauBuka : TemaWarna.merahHabis;
    final Color latarBadge = buka
        ? TemaWarna.latarBadgeHijau(context)
        : TemaWarna.latarBadgeMerah(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TemaWarna.garisBatas(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.access_time_rounded,
                size: 20,
                color: TemaWarna.aksenUtama(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Teks(
                  'Jam Operasional Toko',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: TemaWarna.teksIsi(context),
                  ),
                ),
              ),
              if (info != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: latarBadge,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Teks(
                    info.labelStatus,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: warnaBadge,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Teks(
            info != null
                ? 'Buka pukul ${info.rentangJam}'
                : 'Memuat jadwal dari server...',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: TemaWarna.aksenUtama(context),
            ),
          ),
          const SizedBox(height: 4),
          Teks(
            info != null && !info.buka && info.pesan.isNotEmpty
                ? info.pesan
                : 'Pesanan di luar rentang jam operasional akan ditolak oleh sistem.',
            style: TextStyle(
              fontSize: 12,
              color: info != null && !info.buka
                  ? TemaWarna.merahHabis
                  : TemaWarna.teksRedup(context),
            ),
          ),
        ],
      ),
    );
  }

  LatLng get _patokanKurirTerpilih {
    final kurir = _daftarKurir
        .where((item) => item.id == _kurirTerpilihId)
        .firstOrNull;
    return LatLng(
      kurir?.patokanLatitude ?? -7.9912,
      kurir?.patokanLongitude ?? 112.6208,
    );
  }

  Widget _kartuAlamat() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 20,
                color: TemaWarna.aksenUtama(context),
              ),
              const SizedBox(width: 8),
              Teks(
                'Alamat Pengiriman',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: TemaWarna.teksIsi(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final label in const [
                'Rumah',
                'Kantor',
                'Kampus',
                'Lainnya',
              ])
                ChoiceChip(
                  label: Teks(label),
                  selected: _labelAlamat == label,
                  showCheckmark: false,
                  selectedColor: TemaWarna.latarAksenLembut(context),
                  backgroundColor: TemaWarna.latarInput(context),
                  side: BorderSide(
                    color: _labelAlamat == label
                        ? TemaWarna.aksenHarga(context)
                        : TemaWarna.garisBatas(context),
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _labelAlamat == label
                        ? TemaWarna.teksJudul(context)
                        : TemaWarna.teksRedup(context),
                  ),
                  onSelected: _sedangKirim
                      ? null
                      : (_) => setState(() => _labelAlamat = label),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _namaController,
            textInputAction: TextInputAction.next,
            enabled: !_sedangKirim,
            textCapitalization: TextCapitalization.words,
            style: TextStyle(fontSize: 13.5, color: TemaWarna.teksIsi(context)),
            decoration: _dekorasiInput(
              label: 'Nama Penerima',
              hint: 'Contoh: Budi Santoso',
              kunci: 'nama_penerima',
            ),
            validator: (nilai) {
              final teks = nilai?.trim() ?? '';
              if (teks.isEmpty) return Bahasa.t('Nama penerima wajib diisi');
              if (teks.length < 3) return Bahasa.t('Nama penerima terlalu pendek');
              return null;
            },
            onChanged: _saatNamaDiubah,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            enabled: !_sedangKirim,
            maxLength: 20,
            style: TextStyle(fontSize: 13.5, color: TemaWarna.teksIsi(context)),
            decoration: _dekorasiInput(
              label: 'Nomor WhatsApp',
              hint: 'Contoh: 081234567890',
              kunci: 'phone',
            ).copyWith(counterText: ''),
            validator: (nilai) {
              final teks = nilai?.trim() ?? '';
              final digit = teks.replaceAll(RegExp(r'\D'), '');
              if (teks.isEmpty) return Bahasa.t('Nomor WhatsApp wajib diisi');
              if (digit.length < 9 || digit.length > 15) {
                return Bahasa.t('Nomor WhatsApp tidak valid');
              }
              return null;
            },
            onChanged: (_) => _bersihkanGalatKolom(),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _streetController,
            maxLines: 3,
            enabled: !_sedangKirim,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 180,
            style: TextStyle(fontSize: 13.5, color: TemaWarna.teksIsi(context)),
            decoration: _dekorasiInput(
              label: 'Alamat Lengkap',
              hint: 'Contoh: Jl. Mawar No. 12, RT 02/RW 03',
              kunci: 'street_address',
            ).copyWith(counterText: ''),
            validator: (nilai) {
              final teks = nilai?.trim() ?? '';
              if (teks.isEmpty) return Bahasa.t('Alamat lengkap wajib diisi');
              if (teks.length < 10) {
                return Bahasa.t('Alamat terlalu pendek, tuliskan detail alamat');
              }
              return null;
            },
            onChanged: _saatAlamatDiubah,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _noteController,
            maxLines: 2,
            enabled: !_sedangKirim,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 200,
            style: TextStyle(fontSize: 13.5, color: TemaWarna.teksIsi(context)),
            decoration: _dekorasiInput(
              label: 'Patokan (opsional)',
              hint: 'Contoh: Pagar hitam, sebelah warung kopi',
              kunci: 'detail_note',
            ).copyWith(counterText: ''),
            onChanged: (_) => _bersihkanGalatKolom(),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: TemaWarna.aksenUtama(context),
                  side: BorderSide(color: TemaWarna.aksenUtama(context)),
                ),
                onPressed: _sedangKirim || _sedangAmbilLokasi
                    ? null
                    : _ambilLokasi,
                icon: _sedangAmbilLokasi
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded, size: 18),
                label: Teks(
                  _sedangAmbilLokasi
                      ? 'Mengambil lokasi...'
                      : 'Gunakan lokasi saya',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(width: 8),
              if (_latitude != null && _longitude != null)
                Expanded(
                  child: Teks(
                    'Koordinat tersimpan (${_latitude!.toStringAsFixed(4)}, '
                    '${_longitude!.toStringAsFixed(4)})',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: TemaWarna.isGelap(context)
                          ? const Color(0xFF81C784)
                          : TemaWarna.hijauBuka,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<String>(
            valueListenable: _statusLokasi,
            builder: (context, teks, _) => Teks(
              teks,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: TemaWarna.teksRedup(context),
              ),
            ),
          ),
          const SizedBox(height: 8),
          PetaLokasi(
            tinggi: 200,
            mapController: _mapController,
            initialCenter: const LatLng(-7.9912, 112.6208),
            initialZoom: 14,
            onTap: (_, titik) => _saatPetaDiklik(titik),
            onMapReady: () {
              _petaSiap = true;
              final target = _targetPeta;
              if (target != null) _geserPetaKe(target);
            },
            children: [
              if (_titikPeta != null)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _rutePeta.length >= 2
                          ? _rutePeta
                          : [_patokanKurirTerpilih, _titikPeta!],
                      color: TemaWarna.cokelatUtama,
                      strokeWidth: 3.5,
                      borderStrokeWidth: 1.5,
                      borderColor: Colors.white,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _patokanKurirTerpilih,
                    width: 34,
                    height: 34,
                    child: Container(
                      decoration: BoxDecoration(
                        color: TemaWarna.cokelatUtama,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(
                        Icons.storefront_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (_titikPeta != null)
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
          const SizedBox(height: 8),
          Teks(
            'Ketuk peta untuk memilih titik, ketik alamat untuk menggeser peta, atau gunakan lokasi perangkat.',
            style: TextStyle(fontSize: 12, color: TemaWarna.teksRedup(context)),
          ),
        ],
      ),
    );
  }

  InputDecoration _dekorasiInput({
    required String label,
    required String hint,
    String? kunci,
  }) {
    // Pesan galat 422 dari server tampil tepat di bawah kolomnya.
    final galat = kunci == null ? null : _galatPerKolom[kunci];

    return InputDecoration(
      labelText: Bahasa.t(label),
      hintText: Bahasa.t(hint),
      errorText: galat == null ? null : Bahasa.t(galat),
      labelStyle: TextStyle(fontSize: 13, color: TemaWarna.teksRedup(context)),
      hintStyle: TextStyle(fontSize: 13, color: TemaWarna.teksRedup(context)),
      filled: true,
      fillColor: TemaWarna.latarInput(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: TemaWarna.garisBatas(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: TemaWarna.garisBatas(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: TemaWarna.aksenUtama(context), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: TemaWarna.merahHabis),
      ),
    );
  }

  void _bersihkanGalatKolom() {
    if (_galatPerKolom.isEmpty) return;
    setState(() => _galatPerKolom = {});
  }

  Widget _kartuKurir() {
    final ringkasan = _keranjang?.ringkasan;
    final ongkir = ringkasan?.ongkosKirim;
    final jarakKm = ringkasan?.jarakKm ??
        _daftarKurir
            .where((k) => k.id == _kurirTerpilihId)
            .firstOrNull
            ?.jarakKm;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Teks(
            'Pilih Kurir Pengantaran',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: TemaWarna.teksIsi(context),
            ),
          ),
          const SizedBox(height: 4),
          if (_sedangSegarkanRingkasan)
            Row(
              children: [
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 1.5),
                ),
                const SizedBox(width: 6),
                Teks(
                  'Menghitung ongkir sesuai jarak...',
                  style: TextStyle(
                    fontSize: 12,
                    color: TemaWarna.teksRedup(context),
                  ),
                ),
              ],
            )
          else if (ongkir != null)
            Teks(
              jarakKm != null
                  ? 'Jarak pengiriman ${jarakKm.toStringAsFixed(1)} km • Ongkos kirim ${formatRupiah(ongkir)}'
                  : 'Ongkos kirim ${formatRupiah(ongkir)}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: TemaWarna.aksenHarga(context),
              ),
            )
          else
            Teks(
              'Pilih titik peta atau lengkapi alamat untuk ongkos kirim sesuai jarak.',
              style: TextStyle(fontSize: 12, color: TemaWarna.teksRedup(context)),
            ),
          const SizedBox(height: 10),
          if (_daftarKurir.isEmpty)
            Teks(
              'Belum ada kurir aktif. Hubungi toko untuk informasi lebih lanjut.',
              style: TextStyle(fontSize: 12, color: TemaWarna.teksRedup(context)),
            )
          else
            for (final kurir in _daftarKurir) ...[
              _pilihanKurir(kurir),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }

  Widget _pilihanKurir(Kurir kurir) {
    final bool nonaktif = !kurir.tersedia;
    final bool terpilih = !nonaktif && _kurirTerpilihId == kurir.id;
    final bool mati = _sedangKirim || _sedangSegarkanRingkasan || nonaktif;

    return Opacity(
      opacity: nonaktif ? 0.55 : 1,
      child: InkWell(
        onTap: mati ? null : () => _pilihKurir(kurir),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: terpilih
                ? TemaWarna.latarAksenLembut(context)
                : TemaWarna.latarInput(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: terpilih
                  ? TemaWarna.aksenUtama(context)
                  : TemaWarna.garisBatas(context),
              width: terpilih ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: terpilih
                      ? TemaWarna.cokelatUtama
                      : TemaWarna.latarKartu(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.delivery_dining_rounded,
                  size: 20,
                  color: terpilih
                      ? Colors.white
                      : TemaWarna.aksenUtama(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Teks(
                            kurir.nama,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: TemaWarna.teksIsi(context),
                            ),
                          ),
                        ),
                        if (nonaktif) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: TemaWarna.latarBadgeMerah(context),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Teks(
                              'Tidak tersedia',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: TemaWarna.merahHabis,
                              ),
                            ),
                          ),
                        ] else if (kurir.disarankan) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: TemaWarna.latarBadgeHijau(context),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Teks(
                              'Sesuai jarak',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: TemaWarna.hijauBuka,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Teks(
                      kurir.jarakKm != null
                          ? '${kurir.wilayah} • ~${kurir.jarakKm!.toStringAsFixed(1)} km'
                          : kurir.wilayah,
                      style: TextStyle(
                        fontSize: 11,
                        color: TemaWarna.teksRedup(context),
                      ),
                    ),
                    if (kurir.labelPatokanJarak != null) ...[
                      const SizedBox(height: 2),
                      Teks(
                        kurir.patokanLatitude != null &&
                                kurir.patokanLongitude != null
                            ? '${kurir.labelPatokanJarak!} (${kurir.patokanLatitude!.toStringAsFixed(4)}, ${kurir.patokanLongitude!.toStringAsFixed(4)})'
                            : kurir.labelPatokanJarak!,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: TemaWarna.aksenUtama(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (nonaktif && kurir.alasanTidakTersedia != null) ...[
                      const SizedBox(height: 2),
                      Teks(
                        kurir.alasanTidakTersedia!,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: TemaWarna.merahHabis,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Teks(
                formatRupiah(kurir.tarifEfektif),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: TemaWarna.aksenHarga(context),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                nonaktif
                    ? Icons.block_rounded
                    : (terpilih
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded),
                color: nonaktif
                    ? TemaWarna.teksRedup(context)
                    : (terpilih
                          ? TemaWarna.aksenUtama(context)
                          : TemaWarna.teksRedup(context)),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  VoucherPelanggan? get _voucherDipilih {
    if (_voucherTerpilihId == null) return null;

    for (final voucher in _voucherAktif) {
      if (voucher.id == _voucherTerpilihId) return voucher;
    }

    return null;
  }

  /// Pratinjau diskon di klien; nilai final tetap dihitung server.
  int _diskonPreview(RingkasanKeranjang ringkasan) {
    final promo = _voucherDipilih?.promo;
    if (promo == null) return 0;

    return promo.perkiraanDiskon(ringkasan.subtotal);
  }

  int? _totalPreview(RingkasanKeranjang ringkasan) {
    final ongkir = ringkasan.ongkosKirim;
    if (ongkir == null) return null;

    final total = ringkasan.subtotal + ongkir - _diskonPreview(ringkasan);

    return total < 0 ? 0 : total;
  }

  Future<void> _muatVoucher() async {
    try {
      final katalog = await _layanan.ambilKatalogPromo();
      if (!mounted) return;
      setState(() {
        _voucherAktif = katalog.voucherAktif;
        if (_voucherTerpilihId != null &&
            !_voucherAktif.any((voucher) => voucher.id == _voucherTerpilihId)) {
          _voucherTerpilihId = null;
        }
      });
    } catch (_) {
      // Voucher opsional: checkout tetap berjalan tanpa voucher.
    }
  }

  Future<void> _bukaHalamanPromo() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (context) => const HalamanPromo()));
    if (mounted) await _muatVoucher();
  }

  MetodePembayaran? get _metodeDipilih {
    for (final metode in _daftarMetode) {
      if (metode.kode == _metodeTerpilih) return metode;
    }

    return _daftarMetode.isEmpty ? null : _daftarMetode.first;
  }

  /// Membuka popup katalog kanal pembayaran ala toko top-up.
  Future<void> _bukaPopupPembayaran() async {
    if (_daftarMetode.isEmpty || _sedangKirim) return;

    final hasil = await tampilkanPopupMetodePembayaran(
      context: context,
      daftarMetode: _daftarMetode,
      kodeTerpilih: _metodeTerpilih,
    );

    if (!mounted || hasil == null) return;
    setState(() => _metodeTerpilih = hasil);
  }

  Widget _kartuMetodePembayaran() {
    final metode = _metodeDipilih;
    final bool mati = _sedangKirim;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 20,
                color: TemaWarna.aksenUtama(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Teks(
                  'Metode Pembayaran',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: TemaWarna.teksIsi(context),
                  ),
                ),
              ),
              if (metode != null)
                TextButton(
                  onPressed: mati ? null : _bukaPopupPembayaran,
                  child: const Teks(
                    'Lihat Semua',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (metode == null)
            Teks(
              'Belum ada metode pembayaran aktif. Hubungi toko untuk informasi lebih lanjut.',
              style: TextStyle(fontSize: 12, color: TemaWarna.teksRedup(context)),
            )
          else
            InkWell(
              onTap: mati ? null : _bukaPopupPembayaran,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: TemaWarna.latarAksenLembut(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: TemaWarna.aksenHarga(context).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: TemaWarna.latarKartu(context),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        ikonMetodePembayaran(metode),
                        size: 20,
                        color: warnaMetodePembayaran(metode),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Teks(
                            labelMetodePembayaran(metode),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: TemaWarna.teksIsi(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Teks(
                            keteranganMetodePembayaran(metode),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: TemaWarna.teksRedup(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.keyboard_arrow_right_rounded,
                      color: TemaWarna.teksRedup(context),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _kartuVoucher() {
    final subtotal = _keranjang?.ringkasan.subtotal ?? 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                size: 20,
                color: TemaWarna.aksenUtama(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Teks(
                  'Voucher & Promo',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: TemaWarna.teksIsi(context),
                  ),
                ),
              ),
              TextButton(
                onPressed: _sedangKirim ? null : _bukaHalamanPromo,
                child: const Teks('Tambah', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          if (_voucherAktif.isEmpty)
            InkWell(
              onTap: _sedangKirim ? null : _bukaHalamanPromo,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: TemaWarna.latarInput(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Teks(
                  'Belum ada voucher. Klaim kode atau tukar poin di halaman Promo.',
                  style: TextStyle(
                    fontSize: 12,
                    color: TemaWarna.teksRedup(context),
                  ),
                ),
              ),
            )
          else ...[
            _opsiVoucher(
              id: null,
              judul: 'Tanpa voucher',
              keterangan: 'Bayar dengan harga normal',
              terpilih: _voucherTerpilihId == null,
              aktif: true,
            ),
            for (final voucher in _voucherAktif) ...[
              const SizedBox(height: 8),
              _opsiVoucher(
                id: voucher.id,
                judul: voucher.promo?.judul ?? 'Voucher MakanYuk!',
                keterangan: _keteranganVoucher(voucher, subtotal),
                terpilih: _voucherTerpilihId == voucher.id,
                aktif: _voucherBolehDipakai(voucher, subtotal),
              ),
            ],
          ],
        ],
      ),
    );
  }

  bool _voucherBolehDipakai(VoucherPelanggan voucher, int subtotal) {
    final promo = voucher.promo;
    if (promo == null) return false;

    return subtotal >= promo.minimalBelanja;
  }

  String _keteranganVoucher(VoucherPelanggan voucher, int subtotal) {
    final promo = voucher.promo;
    if (promo == null) return Bahasa.t(voucher.labelStatus);

    final potongan = promo.labelDiskon.isNotEmpty
        ? promo.labelDiskon
        : Bahasa.t(promo.labelTipe);
    final kode = promo.kode.isEmpty ? '' : '${promo.kode} • ';

    if (!_voucherBolehDipakai(voucher, subtotal)) {
      return '$kode$potongan • Min. ${formatRupiah(promo.minimalBelanja)}';
    }

    return '$kode$potongan';
  }

  Widget _opsiVoucher({
    required int? id,
    required String judul,
    required String keterangan,
    required bool terpilih,
    required bool aktif,
  }) {
    return InkWell(
      onTap: !aktif || _sedangKirim
          ? null
          : () => setState(() => _voucherTerpilihId = id),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: terpilih
              ? TemaWarna.latarAksenLembut(context)
              : TemaWarna.latarInput(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: terpilih
                ? TemaWarna.aksenHarga(context)
                : TemaWarna.garisBatas(context),
            width: terpilih ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              terpilih
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 20,
              color: aktif
                  ? (terpilih
                        ? TemaWarna.aksenHarga(context)
                        : TemaWarna.teksRedup(context))
                  : TemaWarna.garisBatas(context),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Teks(
                    judul,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: aktif
                          ? TemaWarna.teksIsi(context)
                          : TemaWarna.teksRedup(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Teks(
                    keterangan,
                    style: TextStyle(
                      fontSize: 11,
                      color: TemaWarna.teksRedup(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kartuItem(IsiKeranjang isi) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Teks(
                'Menu Pesanan',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: TemaWarna.teksIsi(context),
                ),
              ),
              Teks(
                '${isi.jumlahItem} item',
                style: TextStyle(
                  fontSize: 12,
                  color: TemaWarna.teksRedup(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in isi.items) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Teks(
                    '${item.jumlah}x ${item.nama}',
                    style: TextStyle(
                      fontSize: 13,
                      color: TemaWarna.teksIsi(context),
                    ),
                  ),
                ),
                Teks(
                  formatRupiah(item.subtotal),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: TemaWarna.teksIsi(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }

  Widget _kartuRincian(RingkasanKeranjang ringkasan) {
    final bool sedangUbah = _sedangSegarkanRingkasan;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Teks(
            'Rincian Pembayaran',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: TemaWarna.teksIsi(context),
            ),
          ),
          const SizedBox(height: 12),
          if (sedangUbah)
            const LinearProgressIndicator(
              color: TemaWarna.cokelatUtama,
              minHeight: 2,
            )
          else ...[
            _barisRincian('Subtotal Produk', formatRupiah(ringkasan.subtotal)),
            if (_diskonPreview(ringkasan) > 0)
              _barisRincian(
                'Diskon Voucher',
                '−${formatRupiah(_diskonPreview(ringkasan))}',
                warnaNilai: TemaWarna.hijauBuka,
              ),
            _barisRincian(
              'Biaya Pengiriman',
              ringkasan.ongkosKirim == null
                  ? '—'
                  : formatRupiah(ringkasan.ongkosKirim!),
            ),
            const Divider(height: 20),
            _barisRincian(
              'Total Pembayaran',
              _totalPreview(ringkasan) == null
                  ? '—'
                  : formatRupiah(_totalPreview(ringkasan)!),
              tebal: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _bangunBilahBawah() {
    final ringkasan = _keranjang?.ringkasan;
    final bool mati = _sedangKirim || _sedangSegarkanRingkasan;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
      decoration: BoxDecoration(
        color: TemaWarna.latarPermukaan(context),
        border: Border(top: BorderSide(color: TemaWarna.garisBatas(context))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (ringkasan?.ongkosKirim != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Teks(
                        ringkasan?.jarakKm != null
                            ? 'Ongkos kirim (${ringkasan!.jarakKm!.toStringAsFixed(1)} km)'
                            : 'Ongkos kirim',
                        style: TextStyle(
                          fontSize: 12,
                          color: TemaWarna.teksRedup(context),
                        ),
                      ),
                    ),
                    Teks(
                      _sedangSegarkanRingkasan
                          ? 'Menghitung...'
                          : formatRupiah(ringkasan!.ongkosKirim!),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: TemaWarna.teksIsi(context),
                      ),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: Teks(
                    'TOTAL TAGIHAN',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: TemaWarna.teksRedup(context),
                    ),
                  ),
                ),
                Teks(
                  ringkasan == null || _totalPreview(ringkasan) == null
                      ? '—'
                      : formatRupiah(_totalPreview(ringkasan)!),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: TemaWarna.teksIsi(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TombolUtama(
              teks: 'Buat Pesanan',
              warnaLatar: TemaWarna.cokelatUtama,
              sedangMemuat: _sedangKirim,
              onPressed: mati ? null : _buatPesanan,
            ),
          ],
        ),
      ),
    );
  }

  Widget _barisRincian(
    String label,
    String nilai, {
    bool tebal = false,
    Color? warnaNilai,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Teks(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: tebal ? FontWeight.w700 : FontWeight.w400,
                color: tebal
                    ? TemaWarna.teksIsi(context)
                    : TemaWarna.teksRedup(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Teks(
              nilai,
              textAlign: TextAlign.right,
              softWrap: true,
              style: TextStyle(
                fontSize: 13,
                fontWeight: tebal ? FontWeight.w800 : FontWeight.w600,
                color:
                    warnaNilai ??
                    (tebal
                        ? TemaWarna.aksenUtama(context)
                        : TemaWarna.teksIsi(context)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
