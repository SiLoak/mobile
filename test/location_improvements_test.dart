import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siloak_mobile/features/location/data/device_locator.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/domain/service_category.dart';
import 'package:siloak_mobile/features/location/presentation/location_page.dart';
import 'package:siloak_mobile/features/location/presentation/point_detail_page.dart';

import 'location_api_client_test.dart' show pointPayload;

final _baseUri = Uri.parse('http://10.0.2.2:8000');
final _pageScrollable = find.byType(Scrollable).first;

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

class _FixedLocator implements DeviceLocator {
  const _FixedLocator();

  @override
  Future<GeoPoint> currentPosition() async =>
      const GeoPoint(latitude: -6.2, longitude: 106.8);
}

Map<String, dynamic> _listBody({bool near = false}) => {
  'count': 1,
  'origin': near ? {'latitude': -6.2, 'longitude': 106.8} : null,
  'categories': [],
  'results': [pointPayload(id: 1, distanceKm: near ? 1.3 : null)],
};

/// Answers /points/, /points/:id/ (with distance when lat/lng are sent),
/// and /reverse/, recording every request.
LocationApiClient _client(List<Uri> requests) {
  return LocationApiClient(
    baseUri: _baseUri,
    client: MockClient((request) async {
      requests.add(request.url);
      final near = request.url.queryParameters.containsKey('lat');
      final path = request.url.path;
      Object body;
      if (path == '/location/api/reverse/') {
        body = {'address': 'Jakarta Pusat'};
      } else if (path == '/location/api/points/') {
        body = _listBody(near: near);
      } else {
        body = pointPayload(id: 1, distanceKm: near ? 1.3 : null)
          ..['directions_url'] = '';
      }
      return http.Response(jsonEncode(body), 200);
    }),
  );
}

void main() {
  test('formatDistance', () {
    expect(formatDistance(0.4), '400 m');
    expect(formatDistance(1.25), '1,3 km');
  });

  group('LocationApiClient', () {
    test('retries once when the server is slow to answer', () async {
      var calls = 0;
      final client = LocationApiClient(
        baseUri: _baseUri,
        timeout: const Duration(milliseconds: 50),
        client: MockClient((request) async {
          calls++;
          if (calls == 1) {
            await Future<void>.delayed(const Duration(milliseconds: 200));
          }
          return http.Response(jsonEncode(_listBody()), 200);
        }),
      );

      final response = await client.fetchPoints();
      expect(calls, 2);
      expect(response.results.single.id, 1);
    });

    test('gives up after the timeout with a readable message', () async {
      final client = LocationApiClient(
        baseUri: _baseUri,
        timeout: const Duration(milliseconds: 20),
        client: MockClient((request) async {
          await Future<void>.delayed(const Duration(seconds: 1));
          return http.Response('{}', 200);
        }),
      );

      await expectLater(
        client.fetchPoints(),
        throwsA(
          isA<LocationApiException>().having(
            (e) => e.message,
            'message',
            'Server tidak merespons. Periksa koneksi lalu coba lagi.',
          ),
        ),
      );
    });

    test('sorts by name when asked, even with an origin', () async {
      final requests = <Uri>[];
      await _client(requests).fetchPoints(
        origin: const GeoPoint(latitude: -6.2, longitude: 106.8),
        sortByName: true,
      );
      expect(requests.single.queryParameters['sort'], 'name');
    });
  });

  group('PointDetailPage with an origin', () {
    testWidgets('sends the origin, shows the distance, and routes from it', (
      tester,
    ) async {
      final requests = <Uri>[];
      final opened = <Uri>[];
      await tester.pumpWidget(
        _host(
          PointDetailPage(
            pointId: '1',
            client: _client(requests),
            origin: const GeoPoint(latitude: -6.2, longitude: 106.8),
            openLink: (uri) async {
              opened.add(uri);
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(requests.first.queryParameters['lat'], '-6.200000');
      expect(requests.first.queryParameters['lng'], '106.800000');
      final distance = find.byKey(const Key('point-distance'));
      await tester.scrollUntilVisible(distance, 200, scrollable: _pageScrollable);
      expect(find.text('1,3 km dari lokasi asal'), findsOneWidget);

      final button = find.byKey(const Key('point-directions'));
      await tester.scrollUntilVisible(button, 200, scrollable: _pageScrollable);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(opened.single.queryParameters['route'], '-6.2,106.8;-6.3683,106.8312');
    });

    testWidgets('reads the origin from the route query', (tester) async {
      final requests = <Uri>[];
      final router = GoRouter(
        initialLocation: '/location/1?lat=-6.2&lng=106.8',
        routes: [
          GoRoute(
            path: '/location/:pointId',
            builder: (context, state) => Scaffold(
              body: PointDetailPage(
                pointId: state.pathParameters['pointId']!,
                client: _client(requests),
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      expect(requests.first.path, '/location/api/points/1/');
      expect(requests.first.queryParameters['lat'], '-6.200000');
    });

    testWidgets('has no distance without an origin', (tester) async {
      final requests = <Uri>[];
      await tester.pumpWidget(_host(PointDetailPage(pointId: '1', client: _client(requests))));
      await tester.pumpAndSettle();

      expect(requests.first.queryParameters.containsKey('lat'), isFalse);
      expect(find.byKey(const Key('point-distance')), findsNothing);
    });
  });

  testWidgets('LocationPage opens a point with the origin in the route', (
    tester,
  ) async {
    final requests = <Uri>[];
    Uri? openedUri;
    final router = GoRouter(
      initialLocation: '/location',
      routes: [
        GoRoute(
          path: '/location',
          builder: (context, state) => Scaffold(
            body: LocationPage(client: _client(requests), locator: const _FixedLocator()),
          ),
          routes: [
            GoRoute(
              path: ':pointId',
              builder: (context, state) {
                openedUri = state.uri;
                return const Scaffold(body: Text('detail'));
              },
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('location-use-gps')));
    await tester.pumpAndSettle();

    final card = find.text('Bank Sampah Melati');
    await tester.scrollUntilVisible(card, 200, scrollable: _pageScrollable);
    await tester.tap(card);
    await tester.pumpAndSettle();

    expect(find.text('detail'), findsOneWidget);
    expect(openedUri?.path, '/location/1');
    expect(openedUri?.queryParameters['lat'], '-6.200000');
    expect(openedUri?.queryParameters['lng'], '106.800000');
  });

  testWidgets('LocationPage switches between nearest and name order', (
    tester,
  ) async {
    final requests = <Uri>[];
    await tester.pumpWidget(
      _host(LocationPage(client: _client(requests), locator: const _FixedLocator())),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('location-sort-name')), findsNothing);
    await tester.tap(find.byKey(const Key('location-use-gps')));
    await tester.pumpAndSettle();

    final byName = find.byKey(const Key('location-sort-name'));
    await tester.ensureVisible(byName);
    await tester.pumpAndSettle();
    await tester.tap(byName);
    await tester.pumpAndSettle();

    final points = requests.where((u) => u.path == '/location/api/points/');
    expect(points.last.queryParameters['sort'], 'name');
    final title = find.text('1 titik');
    await tester.scrollUntilVisible(title, 200, scrollable: _pageScrollable);
    expect(title, findsOneWidget);

    await tester.tap(find.byKey(const Key('location-sort-nearest')));
    await tester.pumpAndSettle();
    expect(points.last.queryParameters['sort'], 'nearest');
  });

  testWidgets('LocationPage reloads on pull to refresh and keeps the list', (
    tester,
  ) async {
    final requests = <Uri>[];
    await tester.pumpWidget(_host(LocationPage(client: _client(requests))));
    await tester.pumpAndSettle();
    final before = requests.length;

    await tester.fling(_pageScrollable, const Offset(0, 400), 1000);
    await tester.pump();
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();

    expect(requests.length, before + 1);
    expect(find.text('Gagal memuat titik'), findsNothing);
  });
}
