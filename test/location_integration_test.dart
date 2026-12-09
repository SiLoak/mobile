import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siloak_mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:siloak_mobile/features/location/data/device_locator.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/presentation/address_picker.dart';
import 'package:siloak_mobile/features/location/presentation/nearest_point_card.dart';

import 'location_api_client_test.dart' show pointPayload;

const _here = GeoPoint(latitude: -6.2, longitude: 106.8);

class _FixedLocator implements DeviceLocator {
  const _FixedLocator();

  @override
  Future<GeoPoint> currentPosition() async => _here;
}

class _DeniedLocator implements DeviceLocator {
  const _DeniedLocator();

  @override
  Future<GeoPoint> currentPosition() async =>
      throw const DeviceLocationException('Izin lokasi ditolak.');
}

LocationApiClient _client(List<Uri> requests, {bool empty = false}) {
  return LocationApiClient(
    baseUri: Uri.parse('http://10.0.2.2:8000'),
    client: MockClient((request) async {
      requests.add(request.url);
      final Object body = switch (request.url.path) {
        '/location/api/reverse/' => {'address': 'Jl. Margonda, Depok'},
        '/location/api/geocode/' => {
          'results': [
            {
              'label': 'Stasiun Depok Baru',
              'latitude': -6.391,
              'longitude': 106.818,
            },
          ],
        },
        _ => {
          'count': empty ? 0 : 1,
          'origin': {'latitude': -6.2, 'longitude': 106.8},
          'categories': [],
          'results': empty ? [] : [pointPayload(id: 1, distanceKm: 0.8)],
        },
      };
      return http.Response(jsonEncode(body), 200);
    }),
  );
}

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  test('fetchPoints sends the limit', () async {
    final requests = <Uri>[];
    await _client(requests).fetchPoints(origin: _here, limit: 1);
    expect(requests.single.queryParameters['limit'], '1');
    expect(requests.single.queryParameters['sort'], 'nearest');
  });

  group('NearestPointCard', () {
    testWidgets('asks for GPS only on tap, then shows the nearest point', (
      tester,
    ) async {
      final requests = <Uri>[];
      CollectionPoint? opened;
      GeoPoint? openedFrom;
      await tester.pumpWidget(
        _host(
          NearestPointCard(
            client: _client(requests),
            locator: const _FixedLocator(),
            onOpenPoint: (point, origin) {
              opened = point;
              openedFrom = origin;
            },
          ),
        ),
      );

      expect(requests, isEmpty);
      await tester.tap(find.byKey(const Key('nearest-point-find')));
      await tester.pumpAndSettle();

      expect(requests.single.queryParameters['limit'], '1');
      expect(find.text('Bank Sampah Melati'), findsOneWidget);
      expect(find.text('800 m'), findsOneWidget);

      await tester.tap(find.byKey(const Key('nearest-point-result')));
      expect(opened?.id, 1);
      expect(openedFrom, same(_here));
    });

    testWidgets('explains a GPS failure and lets the user retry', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          NearestPointCard(
            client: _client([]),
            locator: const _DeniedLocator(),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('nearest-point-find')));
      await tester.pumpAndSettle();

      expect(find.text('Izin lokasi ditolak.'), findsOneWidget);
      expect(find.text('Coba lagi'), findsOneWidget);
    });

    testWidgets('says so when no point is nearby', (tester) async {
      await tester.pumpWidget(
        _host(
          NearestPointCard(
            client: _client([], empty: true),
            locator: const _FixedLocator(),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('nearest-point-find')));
      await tester.pumpAndSettle();

      expect(find.text('Belum ada titik di sekitarmu'), findsOneWidget);
    });
  });

  testWidgets('DashboardPage shows the nearest point card', (tester) async {
    await tester.pumpWidget(_host(const DashboardPage()));
    await tester.pumpAndSettle();

    final card = find.byType(NearestPointCard);
    await tester.scrollUntilVisible(
      card,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(card, findsOneWidget);
  });

  group('LocationAddressField', () {
    Future<PickedLocation?> pumpField(
      WidgetTester tester,
      List<Uri> requests,
    ) async {
      PickedLocation? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => LocationAddressField(
                value: picked,
                client: _client(requests),
                locator: const _FixedLocator(),
                onChanged: (value) => setState(() => picked = value),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(LocationAddressField));
      await tester.pumpAndSettle();
      return picked;
    }

    testWidgets('picks the GPS position with its address', (tester) async {
      final requests = <Uri>[];
      await pumpField(tester, requests);

      await tester.tap(find.byKey(const Key('address-use-gps')));
      await tester.pumpAndSettle();
      expect(requests.single.path, '/location/api/reverse/');

      await tester.tap(find.byKey(const Key('address-confirm')));
      await tester.pumpAndSettle();

      expect(find.text('Pilih alamat'), findsNothing);
      expect(find.text('Jl. Margonda, Depok'), findsOneWidget);
    });

    testWidgets('picks a searched place', (tester) async {
      final requests = <Uri>[];
      await pumpField(tester, requests);

      await tester.enterText(
        find.byKey(const Key('address-query-field')),
        'depok baru',
      );
      await tester.tap(find.byKey(const Key('address-search')));
      await tester.pumpAndSettle();
      expect(requests.single.queryParameters['q'], 'depok baru');

      await tester.tap(find.text('Stasiun Depok Baru'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('address-selected')), findsOneWidget);

      await tester.tap(find.byKey(const Key('address-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Stasiun Depok Baru'), findsOneWidget);
    });

    testWidgets('shows a short query error without calling the server', (
      tester,
    ) async {
      final requests = <Uri>[];
      await pumpField(tester, requests);

      await tester.enterText(
        find.byKey(const Key('address-query-field')),
        'ab',
      );
      await tester.tap(find.byKey(const Key('address-search')));
      await tester.pumpAndSettle();

      expect(requests, isEmpty);
      expect(find.text('Kata kunci minimal 3 karakter.'), findsOneWidget);
    });
  });
}
