import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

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

String _labelBintang(int rating) => switch (rating) {
  1 => 'Kurang memuaskan',
  2 => 'Biasa saja',
  3 => 'Cukup enak',
  4 => 'Enak & memuaskan',
  _ => 'Sangat enak & recommended!',
};

/// Sheet ulasan satu menu lengkap dengan rating bintang 1-5, komentar,
/// tombol Buka Kamera (dengan permintaan izin akses kamera), dan pilih galeri.
Future<bool?> tampilkanSheetUlasanProduk({
  required BuildContext context,
  required int produkId,
  required String namaProduk,
  int? pesananId,
  int ratingAwal = 5,
  String? komentarAwal,
  String? fotoUrlAwal,
}) async {
  final layanan = LayananApi();
  final komentarController = TextEditingController(text: komentarAwal ?? '');
  int ratingDipilih = ratingAwal.clamp(1, 5);
  String? fotoLokalPath;
  bool hapusFotoLama = false;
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
              galatForm = 'Kamera atau galeri tidak dapat diakses di perangkat ini.';
            });
          }
        }

        final tampilFotoLama =
            !hapusFotoLama &&
            fotoLokalPath == null &&
            fotoUrlAwal != null &&
            fotoUrlAwal.isNotEmpty;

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
                    'Foto Makanan (Kamera / Galeri)',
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
                          label: const Teks('Buka Kamera'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: sedangKirim
                              ? null
                              : () => pilihFoto(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_rounded, size: 18),
                          label: const Teks('Galeri'),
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

  _DraftUlasanItem(this.item)
    : rating = (item.ulasanSaya?.rating ?? 5).clamp(1, 5),
      controller = TextEditingController(text: item.ulasanSaya?.komentar ?? ''),
      hapusFotoLama = false;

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
                  'Beri bintang 1-5, ulasan, dan foto makanan yang sudah diterima.',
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
                      final tampilLama =
                          !draft.hapusFotoLama &&
                          draft.fotoLokalPath == null &&
                          urlLama != null &&
                          urlLama.isNotEmpty;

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
                            Row(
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
                                    'Kamera',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                const SizedBox(width: 8),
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
