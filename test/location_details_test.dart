import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/service_category.dart';
import 'package:siloak_mobile/features/location/presentation/location_page.dart';
import 'package:siloak_mobile/features/location/presentation/point_detail_page.dart';
import 'package:siloak_mobile/features/location/presentation/widgets/opening_badge.dart';
import 'package:siloak_mobile/features/location/presentation/widgets/static_osm_map.dart';

import 'location_api_client_test.dart' show pointPayload;

final _pageScrollable = find.byType(Scrollable).first;

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

LocationApiClient _clientReturning(Map<String, dynamic> body) {
  return LocationApiClient(
    baseUri: Uri.parse('http://10.0.2.2:8000'),
    client: MockClient((request) async => http.Response(jsonEncode(body), 200)),
  );
}

void main() {
  group('helpers', () {
    test('formatCoordinates uses six decimals', () {
      expect(formatCoordinates(-6.3683, 106.8312), '-6.368300, 106.831200');
    });

    test('serviceDescription falls back to the generic text', () {
      expect(serviceDescription('bank_sampah'), contains('dipilah'));
      expect(serviceDescription('unknown'), kServiceDescriptions['lainnya']);
    });

    test('tilePosition matches the OpenStreetMap tile grid', () {
      final origin = StaticOsmMap.tilePosition(0, 0, 1);
      expect(origin.dx, closeTo(1, 1e-9));
      expect(origin.dy, closeTo(1, 1e-9));

      // Monas, Jakarta: tile 52215/33894 at zoom 16.
      final monas = StaticOsmMap.tilePosition(-6.175392, 106.827153, 16);
      expect(monas.dx.floor(), 52215);
      expect(monas.dy.floor(), 33894);
    });
  });

  group('OpeningBadge', () {
    testWidgets('shows open state with the closing time', (tester) async {
      await tester.pumpWidget(
        _host(const OpeningBadge(isOpen: true, label: 'Buka sampai 16.00')),
      );
      expect(find.text('Buka'), findsOneWidget);
      expect(find.text('sampai 16.00'), findsOneWidget);
    });

    testWidgets('shows closed state with the next opening', (tester) async {
      await tester.pumpWidget(
        _host(const OpeningBadge(isOpen: false, label: 'Tutup · buka Senin 08.00')),
      );
      expect(find.text('Tutup'), findsOneWidget);
      expect(find.text('buka Senin 08.00'), findsOneWidget);
    });

    testWidgets('shows unknown hours', (tester) async {
      await tester.pumpWidget(
        _host(const OpeningBadge(isOpen: null, label: 'Jam belum tersedia')),
      );
      expect(find.text('Jam belum tersedia'), findsOneWidget);
    });
  });

  testWidgets('LocationPage shows the opening status of each point', (tester) async {
    final client = _clientReturning({
      'count': 1,
      'origin': null,
      'categories': [],
      'results': [pointPayload()],
    });

    await tester.pumpWidget(_host(LocationPage(client: client)));
    await tester.pumpAndSettle();

    expect(find.text('Buka'), findsOneWidget);
    expect(find.text('sampai 16.00'), findsOneWidget);
  });

  testWidgets('PointDetailPage shows map, coordinates, hours, and service', (
    tester,
  ) async {
    final client = _clientReturning(pointPayload(id: 1));

    await tester.pumpWidget(_host(PointDetailPage(pointId: '1', client: client)));
    await tester.pumpAndSettle();

    expect(find.byType(StaticOsmMap), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

    final coordinates = find.text('-6.368300, 106.831200');
    await tester.scrollUntilVisible(coordinates, 200, scrollable: _pageScrollable);
    expect(coordinates, findsOneWidget);
    expect(find.byTooltip('Salin koordinat'), findsOneWidget);

    final hours = find.text('Senin - Sabtu, 08.00 - 16.00 WIB');
    await tester.scrollUntilVisible(hours, 200, scrollable: _pageScrollable);
    expect(hours, findsOneWidget);
    expect(find.text('Buka'), findsOneWidget);

    final service = find.text(serviceDescription('bank_sampah'));
    await tester.scrollUntilVisible(service, 200, scrollable: _pageScrollable);
    expect(service, findsOneWidget);
    expect(find.widgetWithText(Chip, 'Bank sampah'), findsOneWidget);
  });

  testWidgets('PointDetailPage explains missing opening hours', (tester) async {
    final payload = pointPayload(id: 4)
      ..['operating_hours'] = ''
      ..['is_open'] = null
      ..['opening_label'] = 'Jam belum tersedia'
      ..['category'] = 'lainnya'
      ..['category_label'] = 'Lainnya';
    final client = _clientReturning(payload);

    await tester.pumpWidget(_host(PointDetailPage(pointId: '4', client: client)));
    await tester.pumpAndSettle();

    final missing = find.text('Jam operasional belum tersedia.');
    await tester.scrollUntilVisible(missing, 200, scrollable: _pageScrollable);
    expect(missing, findsOneWidget);
    expect(find.text('Jam belum tersedia'), findsOneWidget);
  });
}
