import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';

Map<String, dynamic> pointPayload({
  int id = 1,
  String name = 'Bank Sampah Melati',
  String address = 'Jl. Margonda Raya No. 1, Depok',
  double? distanceKm,
}) {
  return {
    'id': id,
    'name': name,
    'address': address,
    'latitude': -6.3683,
    'longitude': 106.8312,
    'operating_hours': 'Senin - Sabtu, 08.00 - 16.00 WIB',
    'is_open': true,
    'opening_label': 'Buka sampai 16.00',
    'category': 'bank_sampah',
    'category_label': 'Bank sampah',
    'distance_km': distanceKm,
    'directions_url': 'https://www.openstreetmap.org/directions',
  };
}

void main() {
  final baseUri = Uri.parse('http://10.0.2.2:8000/');

  group('LocationApiClient.fetchPoints', () {
    test('requests all points and maps them', () async {
      http.Request? captured;
      final client = LocationApiClient(
        baseUri: baseUri,
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'count': 1,
              'origin': null,
              'categories': [],
              'results': [pointPayload()],
            }),
            200,
          );
        }),
      );

      final response = await client.fetchPoints();

      expect(captured?.method, 'GET');
      expect(
        captured?.url.toString(),
        'http://10.0.2.2:8000/location/api/points/',
      );
      expect(response.count, 1);
      expect(response.origin, isNull);
      final point = response.results.single;
      expect(point.id, 1);
      expect(point.name, 'Bank Sampah Melati');
      expect(point.address, 'Jl. Margonda Raya No. 1, Depok');
      expect(point.hasAddress, isTrue);
      expect(point.categoryLabel, 'Bank sampah');
      expect(point.isOpen, isTrue);
      expect(point.distanceKm, isNull);
    });

    test('sends query and origin, sorted nearest', () async {
      http.Request? captured;
      final client = LocationApiClient(
        baseUri: baseUri,
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'count': 1,
              'origin': {'latitude': -6.2, 'longitude': 106.8},
              'categories': [],
              'results': [pointPayload(distanceKm: 1.25)],
            }),
            200,
          );
        }),
      );

      final response = await client.fetchPoints(
        query: '  melati ',
        origin: const GeoPoint(latitude: -6.2, longitude: 106.8),
      );

      final params = captured!.url.queryParameters;
      expect(captured!.url.path, '/location/api/points/');
      expect(params['q'], 'melati');
      expect(params['lat'], '-6.200000');
      expect(params['lng'], '106.800000');
      expect(params['sort'], 'nearest');
      expect(response.origin?.latitude, -6.2);
      expect(response.results.single.distanceKm, 1.25);
    });

    test('maps server validation errors', () async {
      final client = LocationApiClient(
        baseUri: baseUri,
        client: MockClient((request) async {
          return http.Response(
            jsonEncode({
              'errors': {
                'lat': [
                  {'message': 'Isi lat dan lng bersamaan.', 'code': 'invalid'},
                ],
              },
            }),
            400,
          );
        }),
      );

      expect(
        client.fetchPoints(),
        throwsA(
          isA<LocationApiException>()
              .having((e) => e.message, 'message', 'Isi lat dan lng bersamaan.')
              .having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
    });

    test('reports network failures', () async {
      final client = LocationApiClient(
        baseUri: baseUri,
        client: MockClient((request) async {
          throw http.ClientException('offline');
        }),
      );

      expect(client.fetchPoints(), throwsA(isA<LocationApiException>()));
    });
  });

  group('LocationApiClient.fetchPoint', () {
    test('loads one point', () async {
      http.Request? captured;
      final client = LocationApiClient(
        baseUri: baseUri,
        client: MockClient((request) async {
          captured = request;
          return http.Response(jsonEncode(pointPayload(id: 7)), 200);
        }),
      );

      final point = await client.fetchPoint(7);

      expect(captured?.url.toString(), 'http://10.0.2.2:8000/location/api/points/7/');
      expect(point.id, 7);
    });

    test('maps 404 to a readable message', () async {
      final client = LocationApiClient(
        baseUri: baseUri,
        client: MockClient((request) async => http.Response('<h1>Not Found</h1>', 404)),
      );

      expect(
        client.fetchPoint(99),
        throwsA(
          isA<LocationApiException>().having(
            (e) => e.message,
            'message',
            'Titik pengumpulan tidak ditemukan.',
          ),
        ),
      );
    });
  });

  group('LocationApiClient.fetchPointAddress', () {
    test('returns the OpenStreetMap address and its source', () async {
      http.Request? captured;
      final client = LocationApiClient(
        baseUri: baseUri,
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({'address': 'Kukusan, Beji, Depok', 'source': 'openstreetmap'}),
            200,
          );
        }),
      );

      final address = await client.fetchPointAddress(3);

      expect(
        captured?.url.toString(),
        'http://10.0.2.2:8000/location/api/points/3/address/',
      );
      expect(address.address, 'Kukusan, Beji, Depok');
      expect(address.fromOpenStreetMap, isTrue);
    });

    test('surfaces the server error message', () async {
      final client = LocationApiClient(
        baseUri: baseUri,
        client: MockClient((request) async {
          return http.Response(
            jsonEncode({'error': 'Alamat tidak dapat dimuat dari OpenStreetMap.'}),
            502,
          );
        }),
      );

      expect(
        client.fetchPointAddress(3),
        throwsA(
          isA<LocationApiException>().having(
            (e) => e.message,
            'message',
            'Alamat tidak dapat dimuat dari OpenStreetMap.',
          ),
        ),
      );
    });
  });

  group('LocationApiClient.geocode', () {
    test('searches places by text', () async {
      http.Request? captured;
      final client = LocationApiClient(
        baseUri: baseUri,
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'results': [
                {'label': 'Margonda, Depok, Jawa Barat', 'latitude': -6.37, 'longitude': 106.83},
              ],
            }),
            200,
          );
        }),
      );

      final places = await client.geocode(' Margonda ');

      expect(captured?.url.path, '/location/api/geocode/');
      expect(captured?.url.queryParameters['q'], 'Margonda');
      expect(places.single.label, 'Margonda, Depok, Jawa Barat');
      expect(places.single.point.latitude, -6.37);
    });

    test('rejects short keywords without calling the server', () async {
      var called = false;
      final client = LocationApiClient(
        baseUri: baseUri,
        client: MockClient((request) async {
          called = true;
          return http.Response('{}', 200);
        }),
      );

      await expectLater(client.geocode('ab'), throwsA(isA<LocationApiException>()));
      expect(called, isFalse);
    });

    test('maps rate limiting', () async {
      final client = LocationApiClient(
        baseUri: baseUri,
        client: MockClient((request) async {
          return http.Response(
            jsonEncode({'error': 'Terlalu banyak permintaan. Coba lagi dalam 1 menit.'}),
            429,
          );
        }),
      );

      expect(
        client.geocode('Depok'),
        throwsA(
          isA<LocationApiException>()
              .having((e) => e.statusCode, 'statusCode', 429),
        ),
      );
    });
  });
}
