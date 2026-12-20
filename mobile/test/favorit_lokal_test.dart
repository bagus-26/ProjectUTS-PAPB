import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:projek_makanyuk/halaman/halaman_menu_favorit.dart';
import 'package:projek_makanyuk/layanan/layanan_api.dart';

class _LayananApiUji extends LayananApi {
  _LayananApiUji({
    required this.ambilFavoritUji,
    required this.tambahFavoritUji,
    required this.hapusFavoritUji,
  });

  final Future<List<Map<String, dynamic>>> Function() ambilFavoritUji;
  final Future<void> Function(int id) tambahFavoritUji;
  final Future<void> Function(int id) hapusFavoritUji;

  @override
  Future<List<Map<String, dynamic>>> ambilFavorit() => ambilFavoritUji();

  @override
  Future<void> tambahFavorit(int produkId) => tambahFavoritUji(produkId);

  @override
  Future<void> hapusFavorit(int produkId) => hapusFavoritUji(produkId);
}

_LayananApiUji _apiKosong() => _LayananApiUji(
  ambilFavoritUji: () async => <Map<String, dynamic>>[],
  tambahFavoritUji: (_) async {},
  hapusFavoritUji: (_) async {},
);

void main() {
  setUp(FavoritLokal.bersihkan);

  test(
    'cache favorit dibersihkan dan respons sinkronisasi lama diabaikan',
    () async {
      final hasil = Completer<List<Map<String, dynamic>>>();
      final api = _LayananApiUji(
        ambilFavoritUji: () => hasil.future,
        tambahFavoritUji: (_) async {},
        hapusFavoritUji: (_) async {},
      );
      final sinkronisasi = FavoritLokal.sinkronkanDariServer(api: api);

      FavoritLokal.bersihkan();
      hasil.complete(<Map<String, dynamic>>[
        <String, dynamic>{'id': 42, 'nama': 'Favorit akun lama'},
      ]);

      await sinkronisasi;

      expect(FavoritLokal.semua, isEmpty);
    },
  );

  test('galat sinkronisasi diteruskan ke pemanggil', () async {
    final api = _LayananApiUji(
      ambilFavoritUji: () async => throw StateError('jaringan gagal'),
      tambahFavoritUji: (_) async {},
      hapusFavoritUji: (_) async {},
    );

    await expectLater(
      FavoritLokal.sinkronkanDariServer(api: api),
      throwsA(isA<StateError>()),
    );
  });

  test('galat perubahan favorit mengembalikan cache dan diteruskan', () async {
    final produk = <String, dynamic>{'id': 7, 'nama': 'Nasi Goreng'};

    await expectLater(
      FavoritLokal.alihkan(
        produk,
        api: _LayananApiUji(
          ambilFavoritUji: () async => <Map<String, dynamic>>[],
          tambahFavoritUji: (_) async => throw StateError('gagal menambah'),
          hapusFavoritUji: (_) async {},
        ),
      ),
      throwsA(isA<StateError>()),
    );
    expect(FavoritLokal.berisi(7), isFalse);

    await FavoritLokal.alihkan(produk, api: _apiKosong());
    await expectLater(
      FavoritLokal.hapus(
        7,
        api: _LayananApiUji(
          ambilFavoritUji: () async => <Map<String, dynamic>>[],
          tambahFavoritUji: (_) async {},
          hapusFavoritUji: (_) async => throw StateError('gagal menghapus'),
        ),
      ),
      throwsA(isA<StateError>()),
    );

    expect(FavoritLokal.berisi(7), isTrue);
  });
}
