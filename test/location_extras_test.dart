import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siloak_mobile/features/location/data/link_opener.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/presentation/collection_point_picker.dart';
import 'package:siloak_mobile/features/location/presentation/location_page.dart';
import 'package:siloak_mobile/features/location/presentation/point_detail_page.dart';
import 'package:siloak_mobile/features/location/presentation/widgets/static_osm_map.dart';

import 'location_api_client_test.dart' show pointPayload;

final _pageScrollable = find.byType(Scrollable).first;

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

Map<String, dynamic> _listBody() => {
  'count': 2,
  'origin': null,
  'categories': [],
  'results': [
    pointPayload(id: 1),
    pointPayload(id: 2, name: 'Depo Beji')
      ..['latitude'] = -6.3712
      ..['longitude'] = 106.8205,
  ],
};

LocationApiClient _client(Object Function(Uri url) respond) {
  return LocationApiClient(
    baseUri: Uri.parse('http://10.0.2.2:8000'),
    client: MockClient(
      (request) async => http.Response(jsonEncode(respond(request.url)), 200),
    ),
  );
}

void main() {
  group('StaticOsmMap.fitZoom', () {
    test('keeps the closest zoom for one point', () {
      expect(
        StaticOsmMap.fitZoom([(latitude: -6.36, longitude: 106.83)], 360, 220),
        16,
      );
    });

    test('zooms out until spread points fit', () {
      final depok = StaticOsmMap.fitZoom(
        [(latitude: -6.36, longitude: 106.83), (latitude: -6.37, longitude: 106.82)],
        360,
        220,
      );
      final jabodetabek = StaticOsmMap.fitZoom(
        [(latitude: -6.10, longitude: 106.60), (latitude: -6.60, longitude: 107.10)],
        360,
        220,
      );
      expect(depok, lessThanOrEqualTo(16));
      expect(jabodetabek, lessThan(depok));
      expect(jabodetabek, greaterThanOrEqualTo(3));
    });
  });

  test('directionsUri builds an OpenStreetMap route', () {
    final uri = directionsUri(-6.37, 106.83, originLatitude: -6.2, originLongitude: 106.8);
    expect(uri.host, 'www.openstreetmap.org');
    expect(uri.path, '/directions');
    expect(uri.queryParameters['route'], '-6.2,106.8;-6.37,106.83');

    final noOrigin = directionsUri(-6.37, 106.83);
    expect(noOrigin.queryParameters['route'], ';-6.37,106.83');
  });

  group('Lihat rute', () {
    testWidgets('opens the directions link from the server', (tester) async {
      final opened = <Uri>[];
      await tester.pumpWidget(
        _host(
          PointDetailPage(
            pointId: '1',
            client: _client((_) => pointPayload(id: 1)),
            openLink: (uri) async {
              opened.add(uri);
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final button = find.byKey(const Key('point-directions'));
      await tester.scrollUntilVisible(button, 200, scrollable: _pageScrollable);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(opened.single.toString(), 'https://www.openstreetmap.org/directions');
    });

    testWidgets('falls back to coordinates and reports a failure', (tester) async {
      final opened = <Uri>[];
      await tester.pumpWidget(
        _host(
          PointDetailPage(
            pointId: '1',
            client: _client((_) => pointPayload(id: 1)..['directions_url'] = ''),
            openLink: (uri) async {
              opened.add(uri);
              return false;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final button = find.byKey(const Key('point-directions'));
      await tester.scrollUntilVisible(button, 200, scrollable: _pageScrollable);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(opened.single.queryParameters['route'], ';-6.3683,106.8312');
      expect(find.text('Tidak ada aplikasi untuk membuka peta.'), findsOneWidget);
    });
  });

  testWidgets('LocationPage shows the points on a map and opens a tapped pin', (
    tester,
  ) async {
    CollectionPoint? opened;
    await tester.pumpWidget(
      _host(LocationPage(client: _client((_) => _listBody()), onOpenPoint: (p) => opened = p)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('location-points-map')), findsNothing);
    final toggle = find.byKey(const Key('location-toggle-map'));
    await tester.scrollUntilVisible(toggle, 200, scrollable: _pageScrollable);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    final map = find.byKey(const Key('location-points-map'));
    await tester.scrollUntilVisible(map, 200, scrollable: _pageScrollable);
    expect(find.byType(StaticOsmMap), findsOneWidget);
    expect(find.byTooltip('Bank Sampah Melati'), findsOneWidget);

    await tester.tap(find.byTooltip('Depo Beji'));
    expect(opened?.id, 2);
  });

  testWidgets('pickCollectionPoint returns the tapped point to the field', (
    tester,
  ) async {
    CollectionPoint? chosen;
    final client = _client((_) => _listBody());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Padding(
              padding: const EdgeInsets.all(16),
              child: CollectionPointField(
                value: chosen,
                client: client,
                onChanged: (point) => setState(() => chosen = point),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Pilih titik'), findsOneWidget);
    await tester.tap(find.byType(CollectionPointField));
    await tester.pumpAndSettle();
    expect(find.text('Pilih titik pengumpulan'), findsOneWidget);

    final point = find.text('Depo Beji');
    await tester.scrollUntilVisible(
      point,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CollectionPointPickerPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(point);
    await tester.pumpAndSettle();

    expect(chosen?.id, 2);
    expect(find.text('Pilih titik pengumpulan'), findsNothing);
    expect(find.text('Depo Beji'), findsOneWidget);
  });
}
