import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:siloak_mobile/features/history/data/activity_repository.dart';
import 'package:siloak_mobile/features/history/presentation/activity_entry_card.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';
import 'package:siloak_mobile/features/wallet/data/wallet_api_client.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_client.dart';

const _baseUri = 'https://test.invalid';
final _uri = Uri.parse(_baseUri);

Map<String, dynamic> _verifiedSubmission() => {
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

Map<String, dynamic> _pendingSubmission() => {
  'id': 's-pending',
  'status': 'pending',
  'incentive_allocation': 'wallet',
  'collection_point': {'id': '4', 'name': 'Titik Uji'},
  'created_at': '2026-12-03T10:00:00Z',
  'items': [
    {
      'waste_type': {'id': '1', 'name': 'Plastik', 'rate_per_kg': 2000},
      'estimated_weight': 1,
    },
  ],
};

Map<String, dynamic> _completedPickup() => {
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

Map<String, dynamic> _activePickup() => {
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

http.Response _json(Object body, {int status = 200}) =>
    http.Response(jsonEncode(body), status);

Future<void> _pumpDashboard(
  WidgetTester tester, {
  required Future<http.Response> Function(http.Request) handler,
}) async {
  tester.view.physicalSize = const Size(1000, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({
    AuthSessionStore.tokenKey: 'fixture-token',
  });
  final repository = ActivityRepository(
    wasteApiClient: WasteApiClient(
      client: MockClient(handler),
      baseUri: _uri,
      store: const AuthSessionStore(),
    ),
    pickupApiClient: PickupApiClient(
      client: MockClient(handler),
      baseUri: _uri,
      store: const AuthSessionStore(),
    ),
  );
  final wallet = WalletApiClient(
    client: MockClient(handler),
    baseUri: _uri,
    store: const AuthSessionStore(),
  );

  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (context, state) => Scaffold(
          body: DashboardPage(repository: repository, walletClient: wallet),
        ),
      ),
      GoRoute(
        path: '/wallet',
        builder: (context, state) => const Scaffold(body: Text('Dompet')),
      ),
      GoRoute(
        path: '/history',
        builder: (context, state) => const Scaffold(body: Text('Riwayat')),
      ),
      GoRoute(
        path: '/waste/new',
        builder: (context, state) => const Scaffold(body: Text('Setor')),
      ),
      GoRoute(
        path: '/pickup/new',
        builder: (context, state) => const Scaffold(body: Text('Jemput')),
      ),
      GoRoute(
        path: '/wallet/donate',
        builder: (context, state) => const Scaffold(body: Text('Donasi')),
      ),
      GoRoute(
        path: '/location',
        builder: (context, state) => const Scaffold(body: Text('Lokasi')),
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
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders the real balance, metrics, and recent activity', (
    tester,
  ) async {
    await _pumpDashboard(
      tester,
      handler: (request) async {
        if (request.url.path == '/api/v1/wallet/') {
          return _json({'balance': 34800});
        }
        if (request.url.path == '/api/v1/waste/submissions/') {
          return _json({
            'results': [_verifiedSubmission(), _pendingSubmission()],
          });
        }
        if (request.url.path == '/api/v1/pickup/') {
          return _json([_completedPickup(), _activePickup()]);
        }
        return http.Response('{}', 404);
      },
    );

    expect(find.text('Rp 34.800'), findsOneWidget);
    expect(find.text('5 kg'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('active-pickup-p-active')),
      findsOneWidget,
    );
    expect(find.byType(ActivityEntryCard), findsNWidgets(3));
    expect(
      find.byKey(const ValueKey('activity-submission-s-verified')),
      findsNothing,
    );
  });

  testWidgets('shows zero balance and empty states without activity', (
    tester,
  ) async {
    await _pumpDashboard(
      tester,
      handler: (request) async {
        if (request.url.path == '/api/v1/wallet/') {
          return _json({'balance': 0});
        }
        if (request.url.path == '/api/v1/waste/submissions/') {
          return _json({'results': []});
        }
        if (request.url.path == '/api/v1/pickup/') {
          return _json([]);
        }
        return http.Response('{}', 404);
      },
    );

    expect(find.text('Rp 0'), findsOneWidget);
    expect(find.text('0 kg'), findsOneWidget);
    expect(find.text('Belum ada pickup aktif'), findsOneWidget);
    expect(find.text('Belum ada aktivitas'), findsOneWidget);
  });
}