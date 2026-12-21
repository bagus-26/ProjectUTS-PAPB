import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projek_makanyuk/layanan/cache_lokal.dart';
import 'package:projek_makanyuk/layanan/galat_api.dart';
import 'package:projek_makanyuk/model/detail_pesanan.dart';
import 'package:projek_makanyuk/model/produk.dart';
import 'package:projek_makanyuk/umum/bahasa.dart';
import 'package:projek_makanyuk/umum/galat_ui.dart';
import 'package:projek_makanyuk/widget/kartu_produk.dart';

void main() {
  test('validasi stok menghitung kekurangan sesungguhnya (20 - 15 = 5 item)', () {
    final galat = GalatApi.bentrok(
      'Stok tidak mencukupi untuk 1 item',
      data: {
        'alasan': 'stok_kurang',
        'item_kurang': [
          {
            'produk_id': 7,
            'nama': 'Ayam Geprek',
            'diminta': 20,
            'tersedia': 15,
          },
        ],
      },
    );

    final pesan = pesanGalat(galat);
    expect(pesan, contains('Tersedia 15 item'));
    expect(pesan, contains('dipesan 20 item'));
    expect(pesan, contains('kekurangan 5 item'));
    expect(pesan, isNot(contains('kekurangan 1 item')));
  });

  testWidgets('Bahasa menormalkan istilah lama diracik menjadi diproses', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('id');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);

    expect(Bahasa.t('Sedang Diracik'), 'Sedang Diproses');
    expect(Bahasa.t('Pesanan sedang diracik'), 'Pesanan sedang diproses');
    expect(
      Bahasa.t('Pembayaran diterima, pesanan segera diracik.'),
      'Pembayaran diterima, pesanan segera diproses.',
    );
  });

  test(
    'CacheLokal menyimpan JSON GET & metadata gambar produk secara permanen di disk',
    () async {
      final dirUji = await Directory.systemTemp.createTemp('makanyuk_cache_test_');
      addTearDown(() async {
        CacheLokal.aturDirektoriUji(null);
        if (await dirUji.exists()) {
          await dirUji.delete(recursive: true);
        }
      });

      CacheLokal.aturDirektoriUji(dirUji, autoPrefetch: false);
      await CacheLokal.simpanResponsGet(
        '/produk',
        isi: {
          'status': 'sukses',
          'code': '200',
          'data': [
            {
              'id': 88,
              'nama': 'Es Jeruk Spesial Admin',
              'kategori': 'Minuman',
              'harga': 9000,
              'stok': 12,
              'tersedia': true,
              'gambar_url': 'http://localhost:8000/api/produk/88/gambar',
            },
          ],
        },
      );

      // Simulasikan restart aplikasi dengan mengosongkan RAM lalu memuat ulang dari disk.
      CacheLokal.aturDirektoriUji(dirUji, autoPrefetch: false);
      final responsOffline = await CacheLokal.ambilResponsGet('/produk');
      expect(responsOffline, isNotNull);
      expect((responsOffline!['data'] as List).length, 1);

      final info = CacheLokal.cariInfoProduk(
        produkId: 88,
        nama: 'Es Jeruk Spesial Admin',
      );
      expect(info, isNotNull);
      expect(info!.kategori, 'Minuman');
      expect(info.gambarUrl, contains('/api/produk/88/gambar'));

      // DetailPesanan tanpa gambar_url eksplisit mewarisi URL & kategori dari cache produk.
      final detail = DetailPesanan.fromJson({
        'id': 1,
        'produk_id': 88,
        'nama_produk': 'Es Jeruk Spesial Admin',
        'harga_satuan': 9000,
        'jumlah': 2,
        'subtotal': 18000,
      });
      expect(detail.kategori, 'Minuman');
      expect(detail.gambarUrl, info.gambarUrl);
    },
  );

  testWidgets(
    'KartuProduk menampilkan lencana Habis & menonaktifkan tombol tambah saat stok 0',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('id');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);

      bool kartuDitekan = false;
      bool tombolTambahDitekan = false;
      const produkHabis = Produk(
        id: 101,
        nama: 'Ayam Bakar Madu',
        harga: 27000,
        kategori: 'Makanan',
        stok: 0,
        tersedia: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 190,
              height: 240,
              child: KartuProduk(
                produk: produkHabis,
                onTap: () => kartuDitekan = true,
                onTambah: () => tombolTambahDitekan = true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Habis'), findsNWidgets(2));
      expect(find.byIcon(Icons.add_rounded), findsNothing);

      await tester.tap(find.text('Ayam Bakar Madu'));
      expect(kartuDitekan, isTrue);
      expect(tombolTambahDitekan, isFalse);
    },
  );
}
