import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/history/data/activity_repository.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_client.dart';

const _baseUri = 'https://test.invalid';

Map<String, dynamic> _submission() => {
  'id': 's-verified',
  'status': 'verified',
  'incentive_allocation': 'wallet',
  'collection_point': {'id': '4', 'name': 'Titik Uji'},
  'created_at': '2026-12-02T10:00:00Z',
  'actual_weight': 1.5,
  'actual_reward': 3000,
  'items': [
    {
      'waste_type': {'id': '1', 'name': 'Plastik', 'rate_per_kg': 2000},
      'estimated_weight': 2,
      'actual_weight': 1.5,
    },
  ],
};

Map<String, dynamic> _pickup() => {
  'id': 'p-active',
  'status': 'PENDING',
  'status_display': 'Menunggu Penugasan',
  'scheduled_date': '2026-12-10T08:00:00Z',
  'time_slot': 'S0810',
  'time_slot_display': '08.00 - 10.00',
  'pickup_address': 'Jl. Melati 2',
  'estimated_weight': 2,
  'created_at': '2026-12-09T08:00:00Z',
};

ActivityRepository _repository(
  Future<http.Response> Function(http.Request) handler,
) {
  final uri = Uri.parse(_baseUri);
  return ActivityRepository(
    wasteApiClient: WasteApiClient(
      client: MockClient(handler),
      baseUri: uri,
      store: const AuthSessionStore(),
    ),
    pickupApiClient: PickupApiClient(
      client: MockClient(handler),
      baseUri: uri,
      store: const AuthSessionStore(),
    ),
  );
}

http.Response _json(Object body, {int status = 200}) =>
    http.Response(jsonEncode(body), status);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      AuthSessionStore.tokenKey: 'fixture-token',
    });
  });

  test('merges submissions and pickups into one history', () async {
    final repository = _repository((request) async {
      if (request.url.path == '/api/v1/waste/submissions/') {
        return _json({
          'results': [_submission()],
        });
      }
      if (request.url.path == '/api/v1/pickup/') {
        return _json([_pickup()]);
      }
      return http.Response('{}', 404);
    });

    final history = await repository.load();

    expect(history.summary.totalActivities, 2);
    expect(history.summary.totalActualWeightKg, closeTo(1.5, 1e-9));
    expect(history.summary.verifiedIncentive, closeTo(3000, 1e-9));
    expect(history.activePickupCount, 1);
  });

  test('propagates a pickup failure', () async {
    final repository = _repository((request) async {
      if (request.url.path == '/api/v1/waste/submissions/') {
        return _json({
          'results': [_submission()],
        });
      }
      if (request.url.path == '/api/v1/pickup/') {
        return http.Response('{}', 500);
      }
      return http.Response('{}', 404);
    });

    await expectLater(repository.load(), throwsA(isA<PickupApiException>()));
  });
}