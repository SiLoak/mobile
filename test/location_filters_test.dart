import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siloak_mobile/features/location/data/device_locator.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/presentation/location_page.dart';

import 'location_api_client_test.dart' show pointPayload;

final _baseUri = Uri.parse('http://10.0.2.2:8000');
final _pageScrollable = find.byType(Scrollable).first;

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

class _FakeLocator implements DeviceLocator {
  _FakeLocator({this.position, this.error});

  final GeoPoint? position;
  final String? error;
  int calls = 0;

  @override
  Future<GeoPoint> currentPosition() async {
    calls++;
    if (error != null) throw DeviceLocationException(error!);
    return position!;
  }
}

Map<String, dynamic> _pointsBody({bool withOrigin = false, double? distance}) {
  return {
    'count': 2,
    'origin': withOrigin ? {'latitude': -6.36, 'longitude': 106.82} : null,
    'categories': [
      {'value': 'bank_sampah', 'label': 'Bank sampah', 'count': 1},
      {'value': 'tps', 'label': 'Tempat pengolahan sampah', 'count': 1},
    ],
    'results': [
      pointPayload(id: 1, distanceKm: distance),
      pointPayload(id: 2, name: 'TPS Kukusan', distanceKm: distance),
    ],
  };
}

/// Records every request and answers /points/ and /reverse/.
LocationApiClient _recordingClient(List<Uri> requests) {
  return LocationApiClient(
    baseUri: _baseUri,
    client: MockClient((request) async {
      requests.add(request.url);
      if (request.url.path == '/location/api/reverse/') {
        return http.Response(jsonEncode({'address': 'Beji, Depok, Jawa Barat'}), 200);
      }
      final near = request.url.queryParameters.containsKey('lat');
      return http.Response(
        jsonEncode(_pointsBody(withOrigin: near, distance: near ? 0.8 : null)),
        200,
      );
    }),
  );
}

Uri _lastPointsRequest(List<Uri> requests) =>
    requests.lastWhere((uri) => uri.path == '/location/api/points/');

void main() {
  group('LocationApiClient filters', () {
    test('sends category and open_now, and radius only with an origin', () async {
      final requests = <Uri>[];
      final client = _recordingClient(requests);

      await client.fetchPoints(category: 'tps', openNow: true, radiusKm: 3);
      var params = requests.last.queryParameters;
      expect(params['category'], 'tps');
      expect(params['open_now'], '1');
      expect(params.containsKey('radius'), isFalse);

      await client.fetchPoints(
        origin: const GeoPoint(latitude: -6.36, longitude: 106.82),
        radiusKm: 2.5,
      );
      params = requests.last.queryParameters;
      expect(params['radius'], '2.5');
      expect(params.containsKey('category'), isFalse);
      expect(params.containsKey('open_now'), isFalse);
    });

    test('parses the categories of a result', () async {
      final response = await _recordingClient([]).fetchPoints();
      expect(response.categories.map((c) => c.value), ['bank_sampah', 'tps']);
      expect(response.categories.first.label, 'Bank sampah');
      expect(response.categories.first.count, 1);
    });

    test('reverseGeocode asks the server for the address of a coordinate', () async {
      final requests = <Uri>[];
      final address = await _recordingClient(requests).reverseGeocode(
        const GeoPoint(latitude: -6.36, longitude: 106.82),
      );
      expect(requests.single.path, '/location/api/reverse/');
      expect(requests.single.queryParameters['lat'], '-6.360000');
      expect(requests.single.queryParameters['lng'], '106.820000');
      expect(address, 'Beji, Depok, Jawa Barat');
    });
  });

  testWidgets('LocationPage filters by service type and opening status', (
    tester,
  ) async {
    final requests = <Uri>[];
    await tester.pumpWidget(_host(LocationPage(client: _recordingClient(requests))));
    await tester.pumpAndSettle();

    expect(find.text('Bank sampah (1)'), findsOneWidget);
    expect(find.text('Tempat pengolahan sampah (1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('location-category-tps')));
    await tester.pumpAndSettle();
    expect(_lastPointsRequest(requests).queryParameters['category'], 'tps');

    await tester.tap(find.byKey(const Key('location-open-now')));
    await tester.pumpAndSettle();
    final params = _lastPointsRequest(requests).queryParameters;
    expect(params['open_now'], '1');
    expect(params['category'], 'tps');

    await tester.tap(find.text('Atur ulang'));
    await tester.pumpAndSettle();
    final reset = _lastPointsRequest(requests).queryParameters;
    expect(reset.containsKey('category'), isFalse);
    expect(reset.containsKey('open_now'), isFalse);
  });

  testWidgets('LocationPage sorts from the GPS position and shows its address', (
    tester,
  ) async {
    final requests = <Uri>[];
    final locator = _FakeLocator(
      position: const GeoPoint(latitude: -6.36, longitude: 106.82),
    );
    await tester.pumpWidget(
      _host(LocationPage(client: _recordingClient(requests), locator: locator)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('location-use-gps')));
    await tester.pumpAndSettle();

    expect(locator.calls, 1);
    final params = _lastPointsRequest(requests).queryParameters;
    expect(params['lat'], '-6.360000');
    expect(params['lng'], '106.820000');
    expect(params['sort'], 'nearest');
    expect(requests.any((uri) => uri.path == '/location/api/reverse/'), isTrue);
    expect(find.text('Dekat: Beji, Depok, Jawa Barat'), findsOneWidget);
    final title = find.text('2 titik terdekat');
    await tester.scrollUntilVisible(title, 200, scrollable: _pageScrollable);
    expect(title, findsOneWidget);

    final radius = find.text('≤ 3 km');
    await tester.ensureVisible(radius);
    await tester.pumpAndSettle();
    await tester.tap(radius);
    await tester.pumpAndSettle();
    expect(_lastPointsRequest(requests).queryParameters['radius'], '3');

    final distance = find.text('800 m').first;
    await tester.scrollUntilVisible(distance, 200, scrollable: _pageScrollable);
    expect(distance, findsOneWidget);
  });

  testWidgets('LocationPage explains when the position is unavailable', (
    tester,
  ) async {
    final requests = <Uri>[];
    final locator = _FakeLocator(error: 'Izin lokasi ditolak.');
    await tester.pumpWidget(
      _host(LocationPage(client: _recordingClient(requests), locator: locator)),
    );
    await tester.pumpAndSettle();
    final before = requests.length;

    await tester.tap(find.byKey(const Key('location-use-gps')));
    await tester.pumpAndSettle();

    expect(find.text('Izin lokasi ditolak.'), findsOneWidget);
    expect(requests.length, before);
    expect(find.byKey(const Key('location-origin-chip')), findsNothing);
  });

  testWidgets('LocationPage keeps "Lokasi saya" when the address lookup fails', (
    tester,
  ) async {
    final client = LocationApiClient(
      baseUri: _baseUri,
      client: MockClient((request) async {
        if (request.url.path == '/location/api/reverse/') {
          return http.Response(jsonEncode({'error': 'Tidak tersedia.'}), 502);
        }
        return http.Response(jsonEncode(_pointsBody(withOrigin: true)), 200);
      }),
    );
    await tester.pumpWidget(
      _host(
        LocationPage(
          client: client,
          locator: _FakeLocator(
            position: const GeoPoint(latitude: -6.36, longitude: 106.82),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('location-use-gps')));
    await tester.pumpAndSettle();

    expect(find.text('Dekat: Lokasi saya'), findsOneWidget);
  });
}
