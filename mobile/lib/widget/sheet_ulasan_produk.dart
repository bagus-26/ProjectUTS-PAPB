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

/// Sheet ulasan satu menu lengkap dengan rating bintang 1-5, komentar,
/// foto (kamera/galeri), dan video (rekam kamera/galeri).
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
        Future<void> pilihFoto(ImageSource sumber) async {
          if (sedangKirim) return;
          if (sumber == ImageSource.camera) {
            final diizinkan = await LayananPerangkat.mintaIzinKamera();
            if (!diizinkan) {
              perbarui(() {
                galatForm =
                    'Izin kamera ditolak. Aktifkan izin kamera agar bisa memotret makanan.';
              });
              return;
            }
          }
          try {
            final file = await ImagePicker().pickImage(
              source: sumber,
              maxWidth: 1024,
              maxHeight: 1024,
              imageQuality: 78,
            );
            if (file == null || !ctx.mounted) return;
            perbarui(() {
              fotoLokalPath = file.path;
              hapusFotoLama = false;
              galatForm = null;
            });
          } catch (_) {
            if (!ctx.mounted) return;
            perbarui(() {
              galatForm =
                  'Kamera atau galeri tidak dapat diakses di perangkat ini.';
            });
          }
        }

        Future<void> pilihVideo(ImageSource sumber) async {
          if (sedangKirim) return;
          if (sumber == ImageSource.camera) {
            final diizinkan = await LayananPerangkat.mintaIzinKamera();
            if (!diizinkan) {
              perbarui(() {
                galatForm =
                    'Izin kamera ditolak. Aktifkan izin kamera agar bisa merekam video makanan.';
              });
              return;
            }
          }
          try {
            final file = await ImagePicker().pickVideo(
              source: sumber,
              maxDuration: const Duration(seconds: 30),
            );
            if (file == null || !ctx.mounted) return;
            final ukuran = await file.length();
            if (ukuran > 10 * 1024 * 1024) {
              perbarui(() {
                galatForm = 'Ukuran video maksimal 10 MB (durasi disarankan ≤ 15 detik).';
              });
              return;
            }
            perbarui(() {
              videoLokalPath = file.path;
              hapusVideoLama = false;
              galatForm = null;
            });
          } catch (_) {
            if (!ctx.mounted) return;
            perbarui(() {
              galatForm =
                  'Kamera video atau galeri tidak dapat diakses di perangkat ini.';
            });
          }
        }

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
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: TemaWarna.garisBatas(ctx),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      final nilai = index + 1;
                      return IconButton(
                        onPressed: sedangKirim
                            ? null
                            : () => perbarui(() => ratingDipilih = nilai),
                        icon: Icon(
                          nilai <= ratingDipilih
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: Colors.amber.shade700,
                          size: 36,
                        ),
                      );
                    }),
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
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: sedangKirim
                              ? null
                              : () => pilihFoto(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_rounded, size: 18),
                          label: const Teks(
                            'Foto Kamera',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: sedangKirim
                              ? null
                              : () => pilihFoto(ImageSource.gallery),
                          icon: const Icon(
                            Icons.photo_library_rounded,
                            size: 18,
                          ),
                          label: const Teks(
                            'Foto Galeri',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: sedangKirim
                              ? null
                              : () => pilihVideo(ImageSource.camera),
                          icon: const Icon(Icons.videocam_rounded, size: 18),
                          label: const Teks(
                            'Rekam Video',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: sedangKirim
                              ? null
                              : () => pilihVideo(ImageSource.gallery),
                          icon: const Icon(
                            Icons.video_library_rounded,
                            size: 18,
                          ),
                          label: const Teks(
                            'Video Galeri',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (fotoLokalPath != null || tampilFotoLama) ...[
                    const SizedBox(height: 10),
                    Stack(
                      alignment: Alignment.topRight,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: fotoLokalPath != null
                              ? Image.file(
                                  File(fotoLokalPath!),
                                  height: 150,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                )
                              : Image.network(
                                  fotoUrlAwal!,
                                  height: 150,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(6),
                          child: IconButton.filled(
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black54,
                            ),
                            onPressed: sedangKirim
                                ? null
                                : () => perbarui(() {
                                    fotoLokalPath = null;
                                    hapusFotoLama = true;
                                  }),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (videoLokalPath != null || tampilVideoLama) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: TemaWarna.latarInput(ctx),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: TemaWarna.garisBatas(ctx)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.videocam_rounded,
                            color: TemaWarna.aksenUtama(ctx),
                          ),
                          const SizedBox(width: 10),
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
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: TemaWarna.teksIsi(ctx),
                                  ),
                                ),
                                if (videoLokalPath != null)
                                  Teks(
                                    _labelUkuranFile(videoLokalPath!),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: TemaWarna.teksRedup(ctx),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (tampilVideoLama)
                            IconButton(
                              tooltip: Bahasa.t('Putar video'),
                              onPressed: () =>
                                  bukaVideoUlasan(ctx, videoUrlAwal),
                              icon: const Icon(Icons.play_circle_fill_rounded),
                            ),
                          IconButton(
                            tooltip: Bahasa.t('Hapus video'),
                            onPressed: sedangKirim
                                ? null
                                : () => perbarui(() {
                                    videoLokalPath = null;
                                    hapusVideoLama = true;
                                  }),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: TemaWarna.merahHabis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (galatForm != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: TemaWarna.latarBadgeMerah(ctx),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Teks(
                              galatForm!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: TemaWarna.merahHabis,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (galatForm!.toLowerCase().contains('kamera'))
                            TextButton(
                              onPressed: LayananPerangkat.bukaPengaturanAplikasi,
                              child: const Teks('Pengaturan'),
                            ),
                        ],
                      ),
                    ),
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
  bool hapusFotoLama;
  String? videoLokalPath;
  bool hapusVideoLama;

  _DraftUlasanItem(this.item)
    : rating = (item.ulasanSaya?.rating ?? 5).clamp(1, 5),
      controller = TextEditingController(text: item.ulasanSaya?.komentar ?? ''),
      hapusFotoLama = false,
      hapusVideoLama = false;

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
        Future<void> pilihFotoDraft(
          _DraftUlasanItem draft,
          ImageSource sumber,
        ) async {
          if (sedangKirim) return;
          if (sumber == ImageSource.camera) {
            final izin = await LayananPerangkat.mintaIzinKamera();
            if (!izin) {
              perbarui(() {
                galatForm =
                    'Izin kamera ditolak. Berikan izin kamera agar bisa foto makanan.';
              });
              return;
            }
          }
          try {
            final file = await ImagePicker().pickImage(
              source: sumber,
              maxWidth: 1024,
              maxHeight: 1024,
              imageQuality: 78,
            );
            if (file == null || !ctx.mounted) return;
            perbarui(() {
              draft.fotoLokalPath = file.path;
              draft.hapusFotoLama = false;
              galatForm = null;
            });
          } catch (_) {
            if (!ctx.mounted) return;
            perbarui(() {
              galatForm = 'Kamera atau galeri gagal dibuka.';
            });
          }
        }

        Future<void> pilihVideoDraft(
          _DraftUlasanItem draft,
          ImageSource sumber,
        ) async {
          if (sedangKirim) return;
          if (sumber == ImageSource.camera) {
            final izin = await LayananPerangkat.mintaIzinKamera();
            if (!izin) {
              perbarui(() {
                galatForm =
                    'Izin kamera ditolak. Berikan izin kamera agar bisa merekam video makanan.';
              });
              return;
            }
          }
          try {
            final file = await ImagePicker().pickVideo(
              source: sumber,
              maxDuration: const Duration(seconds: 30),
            );
            if (file == null || !ctx.mounted) return;
            final ukuran = await file.length();
            if (ukuran > 10 * 1024 * 1024) {
              perbarui(() {
                galatForm = 'Ukuran video maksimal 10 MB.';
              });
              return;
            }
            perbarui(() {
              draft.videoLokalPath = file.path;
              draft.hapusVideoLama = false;
              galatForm = null;
            });
          } catch (_) {
            if (!ctx.mounted) return;
            perbarui(() {
              galatForm = 'Kamera video atau galeri gagal dibuka.';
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
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: TemaWarna.garisBatas(ctx),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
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
                      final urlLama = draft.item.ulasanSaya?.fotoUrl;
                      final urlVideoLama = draft.item.ulasanSaya?.videoUrl;
                      final tampilLama =
                          !draft.hapusFotoLama &&
                          draft.fotoLokalPath == null &&
                          urlLama != null &&
                          urlLama.isNotEmpty;
                      final tampilVideoLama =
                          !draft.hapusVideoLama &&
                          draft.videoLokalPath == null &&
                          urlVideoLama != null &&
                          urlVideoLama.isNotEmpty;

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
                            Row(
                              children: List.generate(5, (i) {
                                final nilai = i + 1;
                                return IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: sedangKirim
                                      ? null
                                      : () => perbarui(
                                          () => draft.rating = nilai,
                                        ),
                                  icon: Icon(
                                    nilai <= draft.rating
                                        ? Icons.star_rounded
                                        : Icons.star_border_rounded,
                                    color: Colors.amber.shade700,
                                    size: 28,
                                  ),
                                );
                              }),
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
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: sedangKirim
                                      ? null
                                      : () => pilihFotoDraft(
                                          draft,
                                          ImageSource.camera,
                                        ),
                                  icon: const Icon(
                                    Icons.camera_alt_rounded,
                                    size: 16,
                                  ),
                                  label: const Teks(
                                    'Foto',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: sedangKirim
                                      ? null
                                      : () => pilihFotoDraft(
                                          draft,
                                          ImageSource.gallery,
                                        ),
                                  icon: const Icon(
                                    Icons.photo_library_rounded,
                                    size: 16,
                                  ),
                                  label: const Teks(
                                    'Galeri',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: sedangKirim
                                      ? null
                                      : () => pilihVideoDraft(
                                          draft,
                                          ImageSource.camera,
                                        ),
                                  icon: const Icon(
                                    Icons.videocam_rounded,
                                    size: 16,
                                  ),
                                  label: const Teks(
                                    'Rekam Video',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: sedangKirim
                                      ? null
                                      : () => pilihVideoDraft(
                                          draft,
                                          ImageSource.gallery,
                                        ),
                                  icon: const Icon(
                                    Icons.video_library_rounded,
                                    size: 16,
                                  ),
                                  label: const Teks(
                                    'Video',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                            if (draft.fotoLokalPath != null || tampilLama) ...[
                              const SizedBox(height: 8),
                              Stack(
                                alignment: Alignment.topRight,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: draft.fotoLokalPath != null
                                        ? Image.file(
                                            File(draft.fotoLokalPath!),
                                            height: 110,
                                            width: double.infinity,
                                            fit: BoxFit.cover,
                                          )
                                        : Image.network(
                                            urlLama!,
                                            height: 110,
                                            width: double.infinity,
                                            fit: BoxFit.cover,
                                          ),
                                  ),
                                  IconButton.filled(
                                    style: IconButton.styleFrom(
                                      backgroundColor: Colors.black54,
                                    ),
                                    onPressed: sedangKirim
                                        ? null
                                        : () => perbarui(() {
                                            draft.fotoLokalPath = null;
                                            draft.hapusFotoLama = true;
                                          }),
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (draft.videoLokalPath != null ||
                                tampilVideoLama) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: TemaWarna.latarKartu(ctx),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: TemaWarna.garisBatas(ctx),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.videocam_rounded,
                                      size: 18,
                                      color: TemaWarna.aksenUtama(ctx),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Teks(
                                        draft.videoLokalPath != null
                                            ? '${_namaBerkas(draft.videoLokalPath!)} (${_labelUkuranFile(draft.videoLokalPath!)})'
                                            : 'Video ulasan tersimpan',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: TemaWarna.teksIsi(ctx),
                                        ),
                                      ),
                                    ),
                                    if (tampilVideoLama)
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => bukaVideoUlasan(
                                          ctx,
                                          urlVideoLama,
                                        ),
                                        icon: const Icon(
                                          Icons.play_circle_fill_rounded,
                                          size: 20,
                                        ),
                                      ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: sedangKirim
                                          ? null
                                          : () => perbarui(() {
                                              draft.videoLokalPath = null;
                                              draft.hapusVideoLama = true;
                                            }),
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: TemaWarna.merahHabis,
                                      ),
                                    ),
                                  ],
                                ),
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
                  Teks(
                    galatForm!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: TemaWarna.merahHabis,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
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
