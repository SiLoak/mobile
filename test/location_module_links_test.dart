import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/location/presentation/collection_point_picker.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/presentation/module_links.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';

import 'location_api_client_test.dart' show pointPayload;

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
