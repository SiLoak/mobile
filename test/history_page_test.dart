import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/history/data/activity_repository.dart';
import 'package:siloak_mobile/features/history/presentation/history_page.dart';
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
  'id': 'p-completed',
  'status': 'COMPLETED',
  'status_display': 'Selesai',
  'scheduled_date': '2026-12-04T08:00:00Z',
  'time_slot': 'S0810',
  'time_slot_display': '08.00 - 10.00',
  'pickup_address': 'Jl. Mawar 1',
  'estimated_weight': 4,
  'actual_weight': 3.5,
  'estimated_reward': 4000,
  'actual_reward': 3500,
  'created_at': '2026-12-04T08:00:00Z',
  'completed_at': '2026-12-04T09:00:00Z',
  'verified_at': '2026-12-05T08:00:00Z',
};

http.Response _json(Object body, {int status = 200}) =>
    http.Response(jsonEncode(body), status);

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

Future<void> _pumpHistory(
  WidgetTester tester, {
  required Future<http.Response> Function(http.Request) handler,
}) async {
  SharedPreferences.setMockInitialValues({
    AuthSessionStore.tokenKey: 'fixture-token',
  });
  final router = GoRouter(
    initialLocation: '/history',
    routes: [
      GoRoute(
        path: '/history',
        builder: (context, state) =>
            Scaffold(body: HistoryPage(repository: _repository(handler))),
      ),
      GoRoute(
        path: '/waste/new',
        builder: (context, state) =>
            const Scaffold(body: Text('Buat setoran')),
      ),
      GoRoute(
        path: '/waste/:id',
        builder: (context, state) => Scaffold(
          appBar: AppBar(leading: const BackButton()),
          body: Text('Detail setoran ${state.pathParameters['id']}'),
        ),
      ),
      GoRoute(
        path: '/pickup/:id',
        builder: (context, state) => Scaffold(
          appBar: AppBar(leading: const BackButton()),
          body: Text('Detail pickup ${state.pathParameters['id']}'),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MaterialApp.router(
      theme: ThemeData(useMaterial3: true),
      routerConfig: router,
    ),
  );
}

void main() {
  testWidgets('shows a loading state then the merged summary and entries', (
    tester,
  ) async {
    final waste = Completer<http.Response>();
    await _pumpHistory(
      tester,
      handler: (request) {
        if (request.url.path == '/api/v1/waste/submissions/') {
          return waste.future;
        }
        return Future.value(_json([_pickup()]));
      },
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('history-loading')), findsOneWidget);

    waste.complete(
      _json({
        'results': [_submission()],
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('Total aktivitas'), findsOneWidget);
    expect(find.text('5 kg'), findsOneWidget);
    expect(find.text('Rp 6.500'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('activity-submission-s-verified')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('activity-pickup-p-completed')),
      findsOneWidget,
    );
  });

  testWidgets('shows an error and retries', (tester) async {
    var requests = 0;
    await _pumpHistory(
      tester,
      handler: (request) async {
        if (request.url.path == '/api/v1/waste/submissions/') {
          requests++;
          if (requests == 1) return http.Response('{}', 500);
          return _json({
            'results': [_submission()],
          });
        }
        return _json([_pickup()]);
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('Riwayat gagal dimuat'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('retry-history')));
    await tester.pumpAndSettle();

    expect(requests, 2);
    expect(find.text('Total aktivitas'), findsOneWidget);
  });

  testWidgets('shows the empty state with a create action', (tester) async {
    await _pumpHistory(
      tester,
      handler: (request) async {
        if (request.url.path == '/api/v1/waste/submissions/') {
          return _json({'results': []});
        }
        return _json([]);
      },
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('empty-history')), findsOneWidget);
    expect(find.text('Belum ada aktivitas'), findsOneWidget);
    expect(find.text('Buat setoran pertama'), findsOneWidget);
  });

  testWidgets('opens detail and refreshes on return', (tester) async {
    var wasteRequests = 0;
    await _pumpHistory(
      tester,
      handler: (request) async {
        if (request.url.path == '/api/v1/waste/submissions/') {
          wasteRequests++;
          return _json({
            'results': [_submission()],
          });
        }
        return _json([_pickup()]);
      },
    );
    await tester.pumpAndSettle();
    expect(wasteRequests, 1);

    final pickupCard = find.byKey(
      const ValueKey('activity-pickup-p-completed'),
    );
    await tester.ensureVisible(pickupCard);
    await tester.pumpAndSettle();
    await tester.tap(pickupCard);
    await tester.pumpAndSettle();

    expect(find.text('Detail pickup p-completed'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(wasteRequests, 2);
  });
}