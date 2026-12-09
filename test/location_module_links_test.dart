import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/presentation/collection_point_picker.dart';
import 'package:siloak_mobile/features/location/presentation/module_links.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_client.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_contract.dart';
import 'package:siloak_mobile/features/waste/presentation/new_submission_page.dart';

import 'location_api_client_test.dart' show pointPayload;

LocationApiClient _locationClient() => LocationApiClient(
  baseUri: Uri.parse('https://test.invalid'),
  client: MockClient(
    (request) async => http.Response(
      jsonEncode({
        'count': 1,
        'origin': null,
        'categories': [],
        'results': [pointPayload(id: 7, name: 'Bank Sampah Peta')],
      }),
      200,
    ),
  ),
);

Future<void> _scrollUntil(WidgetTester tester, Finder target) async {
  final scrollable = find.byType(Scrollable).first;
  for (var i = 0; i < 30 && target.evaluate().isEmpty; i++) {
    await tester.drag(scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  group('PickupApiClient.createPickup', () {
    Future<Map<String, dynamic>> sentBody({double? lat, double? lng}) async {
      SharedPreferences.setMockInitialValues({
        AuthSessionStore.tokenKey: 'fixture-token',
      });
      late Map<String, dynamic> body;
      final api = PickupApiClient(
        baseUri: Uri.parse('https://test.invalid'),
        client: MockClient((request) async {
          body = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response('{}', 500);
        }),
      );
      await expectLater(
        api.createPickup(
          pickupAddress: 'Jl. Margonda',
          scheduledDate: DateTime(2026, 12, 10),
          timeSlot: 'morning',
          incentiveAllocation: 'wallet',
          items: {1: 2},
          latitude: lat,
          longitude: lng,
        ),
        throwsA(anything),
      );
      return body;
    }

    test('sends the coordinates picked from the location module', () async {
      final body = await sentBody(lat: -6.3683, lng: 106.8312);
      expect(body['latitude'], '-6.368300');
      expect(body['longitude'], '106.831200');
    });

    test('leaves the coordinates out for a typed address', () async {
      final body = await sentBody();
      expect(body.containsKey('latitude'), isFalse);
      expect(body.containsKey('longitude'), isFalse);
    });
  });

  testWidgets('waste form selects a point picked from the location module', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      AuthSessionStore.tokenKey: 'fixture-token',
    });
    final waste = WasteApiClient(
      baseUri: Uri.parse('https://test.invalid'),
      store: const AuthSessionStore(),
      client: MockClient((request) async {
        final Object body = switch (request.url.path) {
          WasteApiContract.wasteTypesPath => {
            'results': [
              {'id': '1', 'name': 'Kardus', 'rate_per_kg': 2000},
            ],
          },
          WasteApiContract.collectionPointsPath => {
            'results': [
              {'id': '20', 'name': 'Titik Uji'},
            ],
          },
          _ => {},
        };
        return http.Response(jsonEncode(body), 200);
      }),
    );
    addTearDown(waste.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NewSubmissionPage(
            apiClient: waste,
            locationClient: _locationClient(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.byKey(const Key('location-pick-point'));
    await _scrollUntil(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Pilih titik pengumpulan'), findsOneWidget);

    final picked = find.text('Bank Sampah Peta');
    await tester.scrollUntilVisible(
      picked,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CollectionPointPickerPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(picked);
    await tester.pumpAndSettle();

    expect(find.text('Pilih titik pengumpulan'), findsNothing);
    final option = find.byKey(const ValueKey('collection-point-7'));
    await _scrollUntil(tester, option);
    expect(
      find.descendant(
        of: option,
        matching: find.text('Dipilih untuk setoran ini'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('PickPointButton returns the point tapped in the picker', (
    tester,
  ) async {
    CollectionPoint? picked;
    final client = LocationApiClient(
      baseUri: Uri.parse('https://test.invalid'),
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'count': 1,
            'origin': null,
            'categories': [],
            'results': [pointPayload(id: 7, name: 'Bank Sampah Peta')],
          }),
          200,
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PickPointButton(client: client, onPicked: (p) => picked = p),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('location-pick-point')));
    await tester.pumpAndSettle();
    final point = find.text('Bank Sampah Peta');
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
    await tester.tap(point);
    await tester.pumpAndSettle();

    expect(picked?.id, 7);
    expect(find.byType(CollectionPointPickerPage), findsNothing);
  });

  group('PointLocationButton', () {
    testWidgets('opens the location detail route for a server id', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) =>
                const Scaffold(body: PointLocationButton(pointId: '12')),
          ),
          GoRoute(
            path: '/location/:pointId',
            builder: (context, state) => Scaffold(
              body: Text('lokasi ${state.pathParameters['pointId']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));

      await tester.tap(find.byKey(const Key('location-open-point')));
      await tester.pumpAndSettle();
      expect(find.text('lokasi 12'), findsOneWidget);
    });

    testWidgets('hides itself without a server id', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: PointLocationButton(pointId: '')),
        ),
      );
      expect(find.byKey(const Key('location-open-point')), findsNothing);
    });
  });
}
