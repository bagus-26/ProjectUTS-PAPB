import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../layanan/galat_api.dart';
import '../layanan/layanan_api.dart';
import '../layanan/layanan_perangkat.dart';
import '../model/detail_pesanan.dart';
import '../umum/bahasa.dart';
import '../umum/tema_warna.dart';

const int _batasUkuranVideoBytes = 10 * 1024 * 1024;
const Duration _batasDurasiVideo = Duration(seconds: 30);

/// Menampilkan pratinjau penuh foto ulasan dengan dukungan zoom.
Future<void> tampilkanPratinjauFotoUlasan(
  BuildContext context,
  String fotoUrl,
) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.all(16),
      child: Stack(
        children: [
          InteractiveViewer(
            child: Center(
              child: Image.network(
                fotoUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Padding(
                  padding: EdgeInsets.all(32),
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white70,
                    size: 48,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: Colors.black54),
              onPressed: () => Navigator.of(ctx).pop(),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Membuka video ulasan di pemutar video / browser perangkat.
Future<void> bukaVideoUlasan(BuildContext context, String videoUrl) async {
  final uri = Uri.tryParse(videoUrl);
  if (uri == null) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Teks('Video ulasan tidak dapat dibuka.')),
    );
  }
}

/// Helper pemilihan foto (kamera/galeri) beserta permintaan izin kamera runtime.
Future<({String? path, String? galat})> _pilihMediaFoto(
  ImageSource sumber,
) async {
  if (sumber == ImageSource.camera) {
    final diizinkan = await LayananPerangkat.mintaIzinKamera();
    if (!diizinkan) {
      return (
        path: null,
        galat:
            'Izin kamera ditolak. Aktifkan izin kamera agar bisa memotret makanan.',
      );
    }
  }

  try {
    final file = await ImagePicker().pickImage(
      source: sumber,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 78,
    );
    return (path: file?.path, galat: null);
  } catch (_) {
    return (
      path: null,
      galat: 'Kamera atau galeri tidak dapat diakses di perangkat ini.',
    );
  }
}

/// Helper perekaman/pemilihan video (maks. 10 MB, 30 detik) beserta izin kamera.
Future<({String? path, String? galat})> _pilihMediaVideo(
  ImageSource sumber,
) async {
  if (sumber == ImageSource.camera) {
    final diizinkan = await LayananPerangkat.mintaIzinKamera();
    if (!diizinkan) {
      return (
        path: null,
        galat:
            'Izin kamera ditolak. Aktifkan izin kamera agar bisa merekam video makanan.',
      );
    }
  }

  try {
    final file = await ImagePicker().pickVideo(
      source: sumber,
      maxDuration: _batasDurasiVideo,
    );
    if (file == null) return (path: null, galat: null);

    final ukuran = await file.length();
    if (ukuran > _batasUkuranVideoBytes) {
      return (
        path: null,
        galat:
            'Ukuran video maksimal 10 MB (durasi disarankan ≤ 15 detik).',
      );
    }
    return (path: file.path, galat: null);
  } catch (_) {
    return (
      path: null,
      galat: 'Kamera video atau galeri tidak dapat diakses di perangkat ini.',
    );
  }
}

String _namaBerkas(String path) => path.split(Platform.pathSeparator).last;

String _labelUkuranFile(String path) {
  try {
    final bytes = File(path).lengthSync();
    final mb = bytes / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  } catch (_) {
    return '';
  }
}

String _labelBintang(int rating) => switch (rating) {
  1 => 'Kurang memuaskan',
  2 => 'Biasa saja',
  3 => 'Cukup enak',
  4 => 'Enak & memuaskan',
  _ => 'Sangat enak & recommended!',
};

/// Sheet ulasan satu menu lengkap dengan rating bintang 1–5, komentar, foto, dan video.
Future<bool?> tampilkanSheetUlasanProduk({
  required BuildContext context,
  required int produkId,
  required String namaProduk,
  int? pesananId,
  int ratingAwal = 5,
  String? komentarAwal,
  String? fotoUrlAwal,
  String? videoUrlAwal,
}) async {
  final layanan = LayananApi();
  final komentarController = TextEditingController(text: komentarAwal ?? '');
  int ratingDipilih = ratingAwal.clamp(1, 5);
  String? fotoLokalPath;
  bool hapusFotoLama = false;
  String? videoLokalPath;
  bool hapusVideoLama = false;
  bool sedangKirim = false;
  String? galatForm;

  final hasil = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, perbarui) {
        final tampilFotoLama =
            !hapusFotoLama &&
            fotoLokalPath == null &&
            fotoUrlAwal != null &&
            fotoUrlAwal.isNotEmpty;
        final tampilVideoLama =
            !hapusVideoLama &&
            videoLokalPath == null &&
            videoUrlAwal != null &&
            videoUrlAwal.isNotEmpty;

        Future<void> ambilFoto(ImageSource sumber) async {
          if (sedangKirim) return;
          final hasilFoto = await _pilihMediaFoto(sumber);
          if (!ctx.mounted) return;
          if (hasilFoto.galat != null) {
            perbarui(() => galatForm = hasilFoto.galat);
          } else if (hasilFoto.path != null) {
            perbarui(() {
              fotoLokalPath = hasilFoto.path;
              hapusFotoLama = false;
              galatForm = null;
            });
          }
        }

        Future<void> ambilVideo(ImageSource sumber) async {
          if (sedangKirim) return;
          final hasilVideo = await _pilihMediaVideo(sumber);
          if (!ctx.mounted) return;
          if (hasilVideo.galat != null) {
            perbarui(() => galatForm = hasilVideo.galat);
          } else if (hasilVideo.path != null) {
            perbarui(() {
              videoLokalPath = hasilVideo.path;
              hapusVideoLama = false;
              galatForm = null;
            });
          }
        }

        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            decoration: BoxDecoration(
              color: TemaWarna.latarKartu(ctx),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _PeganganSheet(),
                  const SizedBox(height: 14),
                  Teks(
                    'Ulas $namaProduk',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: TemaWarna.teksIsi(ctx),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Teks(
                    _labelBintang(ratingDipilih),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: TemaWarna.aksenHarga(ctx),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _PemilihBintang(
                    rating: ratingDipilih,
                    ukuran: 36,
                    aktif: !sedangKirim,
                    terpusat: true,
                    saatPilih: (nilai) => perbarui(() => ratingDipilih = nilai),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: komentarController,
                    maxLines: 3,
                    maxLength: 500,
                    enabled: !sedangKirim,
                    decoration: InputDecoration(
                      hintText: Bahasa.t(
                        'Ceritakan rasa, porsi, atau kemasan menu ini...',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Teks(
                    'Foto & Video Makanan (Maks. 5 MB / 10 MB)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: TemaWarna.teksIsi(ctx),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _TombolMediaUlasan(
                    aktif: !sedangKirim,
                    saatFotoKamera: () => ambilFoto(ImageSource.camera),
                    saatFotoGaleri: () => ambilFoto(ImageSource.gallery),
                    saatVideoKamera: () => ambilVideo(ImageSource.camera),
                    saatVideoGaleri: () => ambilVideo(ImageSource.gallery),
                  ),
                  if (fotoLokalPath != null || tampilFotoLama) ...[
                    const SizedBox(height: 10),
                    _PratinjauFotoUlasan(
                      fotoLokalPath: fotoLokalPath,
                      fotoUrl: tampilFotoLama ? fotoUrlAwal : null,
                      tinggi: 150,
                      saatHapus: sedangKirim
                          ? null
                          : () => perbarui(() {
                              fotoLokalPath = null;
                              hapusFotoLama = true;
                            }),
                    ),
                  ],
                  if (videoLokalPath != null || tampilVideoLama) ...[
                    const SizedBox(height: 10),
                    _PratinjauVideoUlasan(
                      videoLokalPath: videoLokalPath,
                      videoUrl: tampilVideoLama ? videoUrlAwal : null,
                      saatHapus: sedangKirim
                          ? null
                          : () => perbarui(() {
                              videoLokalPath = null;
                              hapusVideoLama = true;
                            }),
                    ),
                  ],
                  if (galatForm != null) ...[
                    const SizedBox(height: 10),
                    _BannerGalatForm(pesan: galatForm!),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: TemaWarna.cokelatUtama,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: sedangKirim
                          ? null
                          : () async {
                              perbarui(() {
                                sedangKirim = true;
                                galatForm = null;
                              });
                              try {
                                await layanan.kirimUlasanProduk(
                                  produkId: produkId,
                                  rating: ratingDipilih,
                                  komentar: komentarController.text,
                                  pesananId: pesananId,
                                  fotoPath: fotoLokalPath,
                                  hapusFoto: hapusFotoLama,
                                  videoPath: videoLokalPath,
                                  hapusVideo: hapusVideoLama,
                                );
                                if (ctx.mounted) Navigator.of(ctx).pop(true);
                              } on GalatApi catch (g) {
                                perbarui(() {
                                  sedangKirim = false;
                                  galatForm = g.pesan;
                                });
                              } catch (_) {
                                perbarui(() {
                                  sedangKirim = false;
                                  galatForm = 'Gagal mengirim ulasan.';
                                });
                              }
                            },
                      child: Teks(
                        sedangKirim ? 'Mengirim Ulasan...' : 'Kirim Ulasan',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  komentarController.dispose();
  return hasil;
}

class _DraftUlasanItem {
  final DetailPesanan item;
  final TextEditingController controller;
  int rating;
  String? fotoLokalPath;
  bool hapusFotoLama = false;
  String? videoLokalPath;
  bool hapusVideoLama = false;

  _DraftUlasanItem(this.item)
    : rating = (item.ulasanSaya?.rating ?? 5).clamp(1, 5),
      controller = TextEditingController(text: item.ulasanSaya?.komentar ?? '');

  void dispose() => controller.dispose();
}

/// Sheet ulasan multi-item untuk pesanan yang telah diterima / selesai.
Future<bool?> tampilkanSheetUlasanPesanan({
  required BuildContext context,
  required int pesananId,
  required List<DetailPesanan> items,
}) async {
  final dapatDiulas = items.where((item) => item.produkId != null).toList();
  if (dapatDiulas.isEmpty) return false;

  final layanan = LayananApi();
  final drafts = dapatDiulas.map(_DraftUlasanItem.new).toList(growable: false);
  bool sedangKirim = false;
  String? galatForm;

  final hasil = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, perbarui) {
        Future<void> ambilFotoDraft(
          _DraftUlasanItem draft,
          ImageSource sumber,
        ) async {
          if (sedangKirim) return;
          final res = await _pilihMediaFoto(sumber);
          if (!ctx.mounted) return;
          if (res.galat != null) {
            perbarui(() => galatForm = res.galat);
          } else if (res.path != null) {
            perbarui(() {
              draft.fotoLokalPath = res.path;
              draft.hapusFotoLama = false;
              galatForm = null;
            });
          }
        }

        Future<void> ambilVideoDraft(
          _DraftUlasanItem draft,
          ImageSource sumber,
        ) async {
          if (sedangKirim) return;
          final res = await _pilihMediaVideo(sumber);
          if (!ctx.mounted) return;
          if (res.galat != null) {
            perbarui(() => galatForm = res.galat);
          } else if (res.path != null) {
            perbarui(() {
              draft.videoLokalPath = res.path;
              draft.hapusVideoLama = false;
              galatForm = null;
            });
          }
        }

        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.88,
            ),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            decoration: BoxDecoration(
              color: TemaWarna.latarKartu(ctx),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _PeganganSheet(),
                const SizedBox(height: 12),
                Teks(
                  'Ulasan & Bintang Pesanan',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: TemaWarna.teksIsi(ctx),
                  ),
                ),
                const SizedBox(height: 2),
                Teks(
                  'Beri bintang 1-5, ulasan, foto, atau video makanan yang sudah diterima.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: TemaWarna.teksRedup(ctx),
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: drafts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, idx) {
                      final draft = drafts[idx];
                      final urlFoto = draft.item.ulasanSaya?.fotoUrl;
                      final urlVideo = draft.item.ulasanSaya?.videoUrl;
                      final tampilFotoLama =
                          !draft.hapusFotoLama &&
                          draft.fotoLokalPath == null &&
                          urlFoto != null &&
                          urlFoto.isNotEmpty;
                      final tampilVideoLama =
                          !draft.hapusVideoLama &&
                          draft.videoLokalPath == null &&
                          urlVideo != null &&
                          urlVideo.isNotEmpty;

                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: TemaWarna.latarInput(ctx),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: TemaWarna.garisBatas(ctx),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Teks(
                              '${draft.item.jumlah}x ${draft.item.namaProduk}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: TemaWarna.teksIsi(ctx),
                              ),
                            ),
                            _PemilihBintang(
                              rating: draft.rating,
                              ukuran: 28,
                              aktif: !sedangKirim,
                              terpusat: false,
                              saatPilih: (nilai) =>
                                  perbarui(() => draft.rating = nilai),
                            ),
                            TextField(
                              controller: draft.controller,
                              maxLines: 2,
                              maxLength: 500,
                              enabled: !sedangKirim,
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: Bahasa.t(
                                  'Tulis ulasan menu ini (opsional)...',
                                ),
                                border: const OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 6),
                            _TombolMediaUlasan(
                              ringkas: true,
                              aktif: !sedangKirim,
                              saatFotoKamera: () =>
                                  ambilFotoDraft(draft, ImageSource.camera),
                              saatFotoGaleri: () =>
                                  ambilFotoDraft(draft, ImageSource.gallery),
                              saatVideoKamera: () =>
                                  ambilVideoDraft(draft, ImageSource.camera),
                              saatVideoGaleri: () =>
                                  ambilVideoDraft(draft, ImageSource.gallery),
                            ),
                            if (draft.fotoLokalPath != null ||
                                tampilFotoLama) ...[
                              const SizedBox(height: 8),
                              _PratinjauFotoUlasan(
                                fotoLokalPath: draft.fotoLokalPath,
                                fotoUrl: tampilFotoLama ? urlFoto : null,
                                tinggi: 110,
                                saatHapus: sedangKirim
                                    ? null
                                    : () => perbarui(() {
                                        draft.fotoLokalPath = null;
                                        draft.hapusFotoLama = true;
                                      }),
                              ),
                            ],
                            if (draft.videoLokalPath != null ||
                                tampilVideoLama) ...[
                              const SizedBox(height: 8),
                              _PratinjauVideoUlasan(
                                videoLokalPath: draft.videoLokalPath,
                                videoUrl: tampilVideoLama ? urlVideo : null,
                                saatHapus: sedangKirim
                                    ? null
                                    : () => perbarui(() {
                                        draft.videoLokalPath = null;
                                        draft.hapusVideoLama = true;
                                      }),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
                if (galatForm != null) ...[
                  const SizedBox(height: 8),
                  _BannerGalatForm(pesan: galatForm!),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: TemaWarna.cokelatUtama,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: sedangKirim
                        ? null
                        : () async {
                            perbarui(() {
                              sedangKirim = true;
                              galatForm = null;
                            });
                            try {
                              for (final draft in drafts) {
                                await layanan.kirimUlasanProduk(
                                  produkId: draft.item.produkId!,
                                  rating: draft.rating,
                                  komentar: draft.controller.text,
                                  pesananId: pesananId,
                                  fotoPath: draft.fotoLokalPath,
                                  hapusFoto: draft.hapusFotoLama,
                                  videoPath: draft.videoLokalPath,
                                  hapusVideo: draft.hapusVideoLama,
                                );
                              }
                              if (ctx.mounted) Navigator.of(ctx).pop(true);
                            } on GalatApi catch (g) {
                              perbarui(() {
                                sedangKirim = false;
                                galatForm = g.pesan;
                              });
                            } catch (_) {
                              perbarui(() {
                                sedangKirim = false;
                                galatForm = 'Gagal mengirim seluruh ulasan.';
                              });
                            }
                          },
                    child: Teks(
                      sedangKirim
                          ? 'Menyimpan Ulasan...'
                          : 'Kirim Semua Ulasan (${drafts.length})',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  for (final d in drafts) {
    d.dispose();
  }
  return hasil;
}

class _PeganganSheet extends StatelessWidget {
  const _PeganganSheet();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 42,
        height: 4,
        decoration: BoxDecoration(
          color: TemaWarna.garisBatas(context),
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }
}

class _PemilihBintang extends StatelessWidget {
  final int rating;
  final double ukuran;
  final bool aktif;
  final bool terpusat;
  final ValueChanged<int> saatPilih;

  const _PemilihBintang({
    required this.rating,
    required this.ukuran,
    required this.aktif,
    required this.terpusat,
    required this.saatPilih,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment:
          terpusat ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: List.generate(5, (i) {
        final nilai = i + 1;
        return IconButton(
          visualDensity: terpusat ? null : VisualDensity.compact,
          onPressed: aktif ? () => saatPilih(nilai) : null,
          icon: Icon(
            nilai <= rating ? Icons.star_rounded : Icons.star_border_rounded,
            color: Colors.amber.shade700,
            size: ukuran,
          ),
        );
      }),
    );
  }
}

class _TombolMediaUlasan extends StatelessWidget {
  final bool aktif;
  final bool ringkas;
  final VoidCallback saatFotoKamera;
  final VoidCallback saatFotoGaleri;
  final VoidCallback saatVideoKamera;
  final VoidCallback saatVideoGaleri;

  const _TombolMediaUlasan({
    required this.aktif,
    this.ringkas = false,
    required this.saatFotoKamera,
    required this.saatFotoGaleri,
    required this.saatVideoKamera,
    required this.saatVideoGaleri,
  });

  @override
  Widget build(BuildContext context) {
    final ikonUkuran = ringkas ? 16.0 : 18.0;
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        OutlinedButton.icon(
          onPressed: aktif ? saatFotoKamera : null,
          icon: Icon(Icons.camera_alt_rounded, size: ikonUkuran),
          label: Teks(
            ringkas ? 'Foto' : 'Foto Kamera',
            style: const TextStyle(fontSize: 12),
          ),
        ),
        OutlinedButton.icon(
          onPressed: aktif ? saatFotoGaleri : null,
          icon: Icon(Icons.photo_library_rounded, size: ikonUkuran),
          label: Teks(
            ringkas ? 'Galeri' : 'Foto Galeri',
            style: const TextStyle(fontSize: 12),
          ),
        ),
        OutlinedButton.icon(
          onPressed: aktif ? saatVideoKamera : null,
          icon: Icon(Icons.videocam_rounded, size: ikonUkuran),
          label: const Teks('Rekam Video', style: TextStyle(fontSize: 12)),
        ),
        OutlinedButton.icon(
          onPressed: aktif ? saatVideoGaleri : null,
          icon: Icon(Icons.video_library_rounded, size: ikonUkuran),
          label: Teks(
            ringkas ? 'Video' : 'Video Galeri',
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _PratinjauFotoUlasan extends StatelessWidget {
  final String? fotoLokalPath;
  final String? fotoUrl;
  final double tinggi;
  final VoidCallback? saatHapus;

  const _PratinjauFotoUlasan({
    this.fotoLokalPath,
    this.fotoUrl,
    required this.tinggi,
    this.saatHapus,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topRight,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: fotoLokalPath != null
              ? Image.file(
                  File(fotoLokalPath!),
                  height: tinggi,
                  width: double.infinity,
                  fit: BoxFit.cover,
                )
              : Image.network(
                  fotoUrl!,
                  height: tinggi,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(6),
          child: IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: Colors.black54),
            onPressed: saatHapus,
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
        ),
      ],
    );
  }
}

class _PratinjauVideoUlasan extends StatelessWidget {
  final String? videoLokalPath;
  final String? videoUrl;
  final VoidCallback? saatHapus;

  const _PratinjauVideoUlasan({
    this.videoLokalPath,
    this.videoUrl,
    this.saatHapus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: TemaWarna.latarKartu(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TemaWarna.garisBatas(context)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.videocam_rounded,
            size: 18,
            color: TemaWarna.aksenUtama(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Teks(
                  videoLokalPath != null
                      ? _namaBerkas(videoLokalPath!)
                      : 'Video ulasan tersimpan',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: TemaWarna.teksIsi(context),
                  ),
                ),
                if (videoLokalPath != null)
                  Teks(
                    _labelUkuranFile(videoLokalPath!),
                    style: TextStyle(
                      fontSize: 11,
                      color: TemaWarna.teksRedup(context),
                    ),
                  ),
              ],
            ),
          ),
          if (videoUrl != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: Bahasa.t('Putar video'),
              onPressed: () => bukaVideoUlasan(context, videoUrl!),
              icon: const Icon(Icons.play_circle_fill_rounded, size: 22),
            ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: Bahasa.t('Hapus video'),
            onPressed: saatHapus,
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: TemaWarna.merahHabis,
            ),
          ),
        ],
      ),
    );
  }
}

class _BannerGalatForm extends StatelessWidget {
  final String pesan;

  const _BannerGalatForm({required this.pesan});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: TemaWarna.latarBadgeMerah(context),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Teks(
              pesan,
              style: const TextStyle(
                fontSize: 12,
                color: TemaWarna.merahHabis,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (pesan.toLowerCase().contains('kamera') ||
              pesan.toLowerCase().contains('camera'))
            TextButton(
              onPressed: LayananPerangkat.bukaPengaturanAplikasi,
              child: const Teks('Pengaturan'),
            ),
        ],
      ),
    );
  }
}
