import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/presentation/location_page.dart';
import 'package:siloak_mobile/features/location/presentation/point_detail_page.dart';

import 'location_api_client_test.dart' show pointPayload;

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  final baseUri = Uri.parse('http://10.0.2.2:8000');

  testWidgets('LocationPage lists points with their addresses', (tester) async {
    final client = LocationApiClient(
      baseUri: baseUri,
      client: MockClient((request) async {
        return _json({
          'count': 2,
          'origin': null,
          'categories': [],
          'results': [
            pointPayload(id: 1),
            pointPayload(id: 2, name: 'TPS Kukusan', address: ''),
          ],
        });
      }),
    );

    await tester.pumpWidget(_host(LocationPage(client: client)));
    await tester.pumpAndSettle();

    expect(find.text('2 titik'), findsOneWidget);
    expect(find.text('Bank Sampah Melati'), findsOneWidget);
    expect(find.text('Jl. Margonda Raya No. 1, Depok'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Alamat belum tersedia'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('TPS Kukusan'), findsOneWidget);
    expect(find.text('Alamat belum tersedia'), findsOneWidget);
  });

  testWidgets('LocationPage searches by name and opens a point', (tester) async {
    final requests = <Uri>[];
    CollectionPoint? opened;
    final client = LocationApiClient(
      baseUri: baseUri,
      client: MockClient((request) async {
        requests.add(request.url);
        final q = request.url.queryParameters['q'];
        return _json({
          'count': 1,
          'origin': null,
          'categories': [],
          'results': [
            pointPayload(id: q == null ? 1 : 5, name: q == null ? 'Bank Sampah Melati' : 'Depo Beji'),
          ],
        });
      }),
    );

    await tester.pumpWidget(
      _host(LocationPage(client: client, onOpenPoint: (p) => opened = p)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('location-query-field')), 'beji');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(requests.last.queryParameters['q'], 'beji');
    await tester.scrollUntilVisible(
      find.text('Depo Beji'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Depo Beji'), findsOneWidget);
    expect(find.text('Bank Sampah Melati'), findsNothing);

    await tester.ensureVisible(find.text('Depo Beji'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Depo Beji'));
    expect(opened?.id, 5);
  });

  testWidgets('LocationPage sorts points near a searched place', (tester) async {
    final requests = <Uri>[];
    final client = LocationApiClient(
      baseUri: baseUri,
      client: MockClient((request) async {
        requests.add(request.url);
        if (request.url.path == '/location/api/geocode/') {
          return _json({
            'results': [
              {'label': 'Margonda, Depok', 'latitude': -6.37, 'longitude': 106.83},
            ],
          });
        }
        final near = request.url.queryParameters.containsKey('lat');
        return _json({
          'count': 1,
          'origin': near ? {'latitude': -6.37, 'longitude': 106.83} : null,
          'categories': [],
          'results': [pointPayload(distanceKm: near ? 0.4 : null)],
        });
      }),
    );

    await tester.pumpWidget(_host(LocationPage(client: client)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('location-place-field')), 'Margonda');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(requests.last.queryParameters['q'], 'Margonda');
    await tester.ensureVisible(find.text('Margonda, Depok'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Margonda, Depok'));
    await tester.pumpAndSettle();

    final params = requests.last.queryParameters;
    expect(requests.last.path, '/location/api/points/');
    expect(params['lat'], '-6.370000');
    expect(params['lng'], '106.830000');
    expect(params['sort'], 'nearest');
    expect(find.byKey(const Key('location-origin-chip')), findsOneWidget);
    expect(find.text('1 titik terdekat'), findsOneWidget);
    expect(find.text('400 m'), findsOneWidget);
  });

  testWidgets('LocationPage shows an error with retry', (tester) async {
    var calls = 0;
    final client = LocationApiClient(
      baseUri: baseUri,
      client: MockClient((request) async {
        calls++;
        if (calls == 1) return http.Response('oops', 500);
        return _json({'count': 0, 'origin': null, 'categories': [], 'results': []});
      }),
    );

    await tester.pumpWidget(_host(LocationPage(client: client)));
    await tester.pumpAndSettle();

    expect(find.text('Gagal memuat titik'), findsOneWidget);
    await tester.ensureVisible(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada data titik'), findsOneWidget);
  });

  testWidgets('PointDetailPage shows the stored address', (tester) async {
    final requests = <Uri>[];
    final client = LocationApiClient(
      baseUri: baseUri,
      client: MockClient((request) async {
        requests.add(request.url);
        return _json(pointPayload(id: 1));
      }),
    );

    await tester.pumpWidget(_host(PointDetailPage(pointId: '1', client: client)));
    await tester.pumpAndSettle();

    expect(find.text('Bank Sampah Melati'), findsOneWidget);
    expect(find.text('Jl. Margonda Raya No. 1, Depok'), findsOneWidget);
    expect(find.text('Sumber: OpenStreetMap'), findsNothing);
    expect(requests.map((u) => u.path), ['/location/api/points/1/']);
  });

  testWidgets('PointDetailPage looks up a missing address on OpenStreetMap', (
    tester,
  ) async {
    final client = LocationApiClient(
      baseUri: baseUri,
      client: MockClient((request) async {
        if (request.url.path.endsWith('/address/')) {
          return _json({'address': 'Kukusan, Beji, Depok', 'source': 'openstreetmap'});
        }
        return _json(pointPayload(id: 2, name: 'TPS Kukusan', address: ''));
      }),
    );

    await tester.pumpWidget(_host(PointDetailPage(pointId: '2', client: client)));
    await tester.pumpAndSettle();

    expect(find.text('TPS Kukusan'), findsOneWidget);
    expect(find.text('Kukusan, Beji, Depok'), findsOneWidget);
    expect(find.text('Sumber: OpenStreetMap'), findsOneWidget);
  });

  testWidgets('PointDetailPage reports an unknown point', (tester) async {
    final client = LocationApiClient(
      baseUri: baseUri,
      client: MockClient((request) async => http.Response('', 404)),
    );

    await tester.pumpWidget(_host(PointDetailPage(pointId: '99', client: client)));
    await tester.pumpAndSettle();

    expect(find.text('Titik pengumpulan tidak ditemukan.'), findsOneWidget);
  });
}
