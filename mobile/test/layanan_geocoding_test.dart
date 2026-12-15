import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projek_makanyuk/layanan/layanan_geocoding.dart';

typedef _Responder = ResponseBody Function(RequestOptions options);

class _MockAdapter implements HttpClientAdapter {
  final _Responder responder;
  final List<String> hostDikunjungi = [];

  _MockAdapter(this.responder);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    hostDikunjungi.add('${options.uri.host}${options.uri.path}');
    return responder(options);
  }
}

Dio _dioDenganAdapter(_MockAdapter adapter) {
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  dio.httpClientAdapter = adapter;
  return dio;
}

void main() {
  test('koordinat → alamat memakai Nominatim bila respons 200', () async {
    final adapter = _MockAdapter((options) {
      expect(options.uri.host, 'nominatim.openstreetmap.org');
      final body = jsonEncode({
        'lat': '-7.9666',
        'lon': '112.6326',
        'display_name': 'Jl. Ijen No. 12, Klojen, Kota Malang',
        'address': {
          'road': 'Jalan Ijen',
          'house_number': '12',
          'suburb': 'Oro-oro Dowo',
          'city': 'Kota Malang',
          'state': 'Jawa Timur',
          'postcode': '65112',
          'country': 'Indonesia',
        },
      });
      return ResponseBody.fromString(body, 200);
    });

    final geocoding = LayananGeocoding(klien: _dioDenganAdapter(adapter));
    final hasil = await geocoding.balikArah(lintang: -7.9666, bujur: 112.6326);

    expect(hasil, isNotNull);
    expect(hasil!.alamat, contains('Jalan Ijen No. 12'));
    expect(hasil.alamat, contains('Kota Malang'));
    expect(adapter.hostDikunjungi, ['nominatim.openstreetmap.org/reverse']);
  });

  test('koordinat → alamat fallback ke Photon saat Nominatim gagal', () async {
    final adapter = _MockAdapter((options) {
      if (options.uri.host == 'nominatim.openstreetmap.org') {
        return ResponseBody.fromString('Service Unavailable', 503);
      }
      expect(options.uri.host, 'photon.komoot.io');
      final body = jsonEncode({
        'features': [
          {
            'geometry': {
              'coordinates': [112.6326, -7.9666],
            },
            'properties': {
              'street': 'Jalan Semeru',
              'housenumber': '5',
              'city': 'Kota Malang',
              'state': 'Jawa Timur',
              'country': 'Indonesia',
            },
          },
        ],
      });
      return ResponseBody.fromString(body, 200);
    });

    final geocoding = LayananGeocoding(klien: _dioDenganAdapter(adapter));
    final hasil = await geocoding.balikArah(lintang: -7.9666, bujur: 112.6326);

    expect(hasil, isNotNull);
    expect(hasil!.alamat, contains('Jalan Semeru No. 5'));
    expect(adapter.hostDikunjungi, [
      'nominatim.openstreetmap.org/reverse',
      'photon.komoot.io/reverse',
    ]);
  });

  test('alamat → koordinat memakai pencarian forward dengan mock', () async {
    final adapter = _MockAdapter((options) {
      expect(options.uri.host, 'nominatim.openstreetmap.org');
      expect(options.uri.path, '/search');
      final body = jsonEncode([
        {
          'lat': '-7.9771',
          'lon': '112.6340',
          'display_name': 'Jalan Ijen, Klojen, Kota Malang',
          'address': {
            'road': 'Jalan Ijen',
            'city': 'Kota Malang',
            'state': 'Jawa Timur',
          },
        },
      ]);
      return ResponseBody.fromString(body, 200);
    });

    final geocoding = LayananGeocoding(klien: _dioDenganAdapter(adapter));
    final hasil = await geocoding.cariAlamat('Jl. Ijen, Klojen, Malang');

    expect(hasil, isNotNull);
    expect(hasil!.lintang, closeTo(-7.9771, 0.0001));
    expect(hasil.bujur, closeTo(112.6340, 0.0001));
    expect(hasil.alamat, contains('Jalan Ijen'));
  });
}
