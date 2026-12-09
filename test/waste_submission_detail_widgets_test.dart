import 'dart:async';
import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_client.dart';
import 'package:siloak_mobile/features/waste/presentation/submission_detail_page.dart';

// Mock HTTP responses below are test fixtures and do not verify live schemas.
Map<String, dynamic> _detailFixture({
  String status = 'pending',
  double estimatedWeight = 2,
  double? actualWeight,
  double? estimatedIncentiveTotal,
  double? actualItemIncentive,
  double? finalIncentive,
  String preference = 'wallet',
}) => {
  'id': '31',
  'status': status,
  'incentive_preference': preference,
  'created_at': '2026-12-01T10:15:00Z',
  'updated_at': '2026-12-02T12:30:00Z',
  'collection_point': {
    'id': '8',
    'name': 'Titik Uji',
    'address': 'Jl. Contoh 8',
    'operating_hours': '09:00-17:00',
    'latitude': -6.2,
    'longitude': 106.8,
  },
  'estimated_incentive_total': ?estimatedIncentiveTotal,
  'final_incentive': ?finalIncentive,
  'items': [
    {
      'waste_type': {'id': '3', 'name': 'Kertas', 'price_per_kg': 2000},
      'estimated_weight': estimatedWeight,
      'actual_weight': ?actualWeight,
      'actual_incentive': ?actualItemIncentive,
    },
    {
      'waste_type': {'id': '4', 'name': 'Kaca'},
      'estimated_weight': 1,
      'actual_weight': ?(actualWeight == null ? null : 0.8),
    },
  ],
};

Future<void> _pumpDetail(
  WidgetTester tester, {
  required Future<http.Response> Function(http.Request) handler,
  String submissionId = '31',
}) async {
  SharedPreferences.setMockInitialValues({
    AuthSessionStore.tokenKey: 'fixture-token',
  });
  final client = WasteApiClient(
    client: MockClient(handler),
    baseUri: Uri.parse('https://test.invalid/api'),
    store: const AuthSessionStore(),
  );
  addTearDown(client.close);

  final router = GoRouter(
    initialLocation: '/waste/$submissionId',
    routes: [
      GoRoute(
        path: '/waste/:submissionId',
        builder: (context, state) => Scaffold(
          body: SubmissionDetailPage(
            submissionId: state.pathParameters['submissionId'] ?? '',
            apiClient: client,
          ),
        ),
      ),
      GoRoute(
        path: '/waste/:submissionId/edit',
        builder: (context, state) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => context.pop(),
              child: Text('Edit ${state.pathParameters['submissionId']}'),
            ),
          ),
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

Future<void> _scrollTo(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  final listView = find.byType(ListView).first;
  for (var attempt = 0; attempt < 20; attempt++) {
    if (target.evaluate().isNotEmpty) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      return;
    }
    await tester.drag(listView, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  fail('Widget with key "$key" did not appear while scrolling.');
}

http.Response _success(Map<String, dynamic> json) =>
    http.Response(jsonEncode(json), 200);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('loads detail by route ID and displays pending information', (
    tester,
  ) async {
    http.Request? request;
    await _pumpDetail(
      tester,
      handler: (value) async {
        request = value;
        return _success(_detailFixture());
      },
    );
    await tester.pumpAndSettle();

    expect(request?.method, 'GET');
    expect(request?.url.path, '/api/waste/submissions/31/');
    expect(request?.headers['Authorization'], 'Bearer fixture-token');
    expect(find.text('Setoran #31'), findsOneWidget);
    expect(find.text('Menunggu Penimbangan'), findsOneWidget);
    expect(
      find.text('Bawa barang ke titik pengumpulan yang dipilih.'),
      findsNothing,
    );
    expect(
      find.text(
        'Bawa barang ke titik pengumpulan yang dipilih. Petugas akan menimbangnya di lokasi.',
      ),
      findsOneWidget,
    );
    expect(find.text('Titik Uji'), findsOneWidget);
    expect(find.text('Jl. Contoh 8'), findsOneWidget);
    expect(find.text('Jam operasional: 09:00-17:00'), findsOneWidget);
    expect(find.text('Berat perkiraan'), findsNWidgets(2));
    expect(find.text('2 kg'), findsOneWidget);
    await _scrollTo(tester, 'edit-submission');
    expect(find.byKey(const ValueKey('edit-submission')), findsOneWidget);
    expect(find.text('Verifikasi'), findsNothing);
  });

  testWidgets('shows a loading indicator before detail response', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    await _pumpDetail(tester, handler: (request) => response.future);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    response.complete(_success(_detailFixture()));
    await tester.pumpAndSettle();
    expect(find.text('Setoran #31'), findsOneWidget);
  });

  testWidgets('shows error and retries the detail request', (tester) async {
    var requests = 0;
    await _pumpDetail(
      tester,
      handler: (request) async {
        requests++;
        if (requests == 1) return http.Response('{"detail":"Gagal"}', 500);
        return _success(_detailFixture());
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('Detail setoran gagal dimuat'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('retry-submission-detail')));
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(find.text('Setoran #31'), findsOneWidget);
  });

  testWidgets('shows a dedicated not-found state', (tester) async {
    await _pumpDetail(
      tester,
      handler: (request) async => http.Response('{}', 404),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pengajuan tidak ditemukan'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('retry-submission-detail')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('edit-submission')), findsNothing);
  });

  testWidgets('handles an empty route ID without issuing a request', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      AuthSessionStore.tokenKey: 'fixture-token',
    });
    var requests = 0;
    final client = WasteApiClient(
      client: MockClient((request) async {
        requests++;
        return _success(_detailFixture());
      }),
      baseUri: Uri.parse('https://test.invalid/api'),
      store: const AuthSessionStore(),
    );
    addTearDown(client.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SubmissionDetailPage(submissionId: '', apiClient: client),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nomor pengajuan tidak valid'), findsOneWidget);
    expect(requests, 0);
    expect(find.byKey(const ValueKey('edit-submission')), findsNothing);
  });

  testWidgets('shows verified actual weight and only backend final incentive', (
    tester,
  ) async {
    await _pumpDetail(
      tester,
      handler: (request) async => _success(
        _detailFixture(
          status: 'verified',
          actualWeight: 1.75,
          actualItemIncentive: 3500,
          finalIncentive: 4321,
          preference: 'donation',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Terverifikasi'), findsOneWidget);
    expect(find.text('Berat aktual'), findsNWidgets(2));
    expect(find.text('1.75 kg'), findsOneWidget);
    await _scrollTo(tester, 'submission-items');
    expect(find.text('Insentif aktual'), findsOneWidget);
    expect(find.text('Rp 3.500'), findsOneWidget);
    await _scrollTo(tester, 'submission-summary');
    expect(find.text('Insentif akhir terverifikasi'), findsOneWidget);
    expect(find.text('Rp 4.321'), findsOneWidget);
    expect(find.text('Donasikan'), findsOneWidget);
    expect(find.byKey(const ValueKey('edit-submission')), findsNothing);
    expect(find.text('Verifikasi'), findsNothing);
  });

  testWidgets('does not present absent actual values as zero', (tester) async {
    await _pumpDetail(
      tester,
      handler: (request) async => _success(_detailFixture(status: 'verified')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Total berat aktual'), findsNothing);
    expect(find.text('Berat aktual'), findsNothing);
    expect(find.text('Insentif akhir terverifikasi'), findsNothing);
    expect(find.text('Rp 0'), findsNothing);
  });

  testWidgets('prefers authoritative backend estimated incentive total', (
    tester,
  ) async {
    await _pumpDetail(
      tester,
      handler: (request) async =>
          _success(_detailFixture(estimatedIncentiveTotal: 7777)),
    );
    await tester.pumpAndSettle();

    await _scrollTo(tester, 'submission-summary');
    expect(find.text('Perkiraan total insentif'), findsOneWidget);
    expect(find.text('Rp 7.777'), findsOneWidget);
  });

  testWidgets('sums only authoritative item incentives for verified total', (
    tester,
  ) async {
    await _pumpDetail(
      tester,
      handler: (request) async => _success(
        _detailFixture(
            status: 'verified',
            actualItemIncentive: 3500,
            finalIncentive: null,
          )
          ..['items'] = [
            {
              'waste_type': {'id': '3', 'name': 'Kertas'},
              'estimated_weight': 2,
              'actual_weight': 1.75,
              'actual_incentive': 3500,
            },
            {
              'waste_type': {'id': '4', 'name': 'Kaca'},
              'estimated_weight': 1,
              'actual_weight': 0.8,
              'actual_incentive': 1250,
            },
          ],
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submission-summary');

    expect(find.text('Insentif akhir terverifikasi'), findsOneWidget);
    expect(find.text('Rp 4.750'), findsOneWidget);
  });

  testWidgets('canceled submissions have no user actions', (tester) async {
    await _pumpDetail(
      tester,
      handler: (request) async => _success(_detailFixture(status: 'canceled')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dibatalkan'), findsOneWidget);
    expect(
      find.text('Pengajuan ini telah dibatalkan dan tidak lagi aktif.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('edit-submission')), findsNothing);
    expect(find.text('Batalkan'), findsNothing);
  });

  testWidgets('unknown status is informational and has no edit controls', (
    tester,
  ) async {
    await _pumpDetail(
      tester,
      handler: (request) async =>
          _success(_detailFixture(status: 'processing_review')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Status belum dikenal'), findsOneWidget);
    expect(
      find.textContaining('Status dari server belum dikenali'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('edit-submission')), findsNothing);
  });

  testWidgets('pending edit action navigates to existing edit route', (
    tester,
  ) async {
    await _pumpDetail(
      tester,
      handler: (request) async => _success(_detailFixture()),
    );
    await tester.pumpAndSettle();

    await _scrollTo(tester, 'edit-submission');
    await tester.tap(find.byKey(const ValueKey('edit-submission')));
    await tester.pumpAndSettle();
    expect(find.text('Edit 31'), findsOneWidget);
  });

  testWidgets(
    'cancellation requires confirmation and confirms backend status',
    (tester) async {
      var detailRequests = 0;
      var deleteRequests = 0;
      await _pumpDetail(
        tester,
        handler: (request) async {
          if (request.method == 'DELETE') {
            deleteRequests++;
            return http.Response('', 204);
          }
          detailRequests++;
          return _success(
            _detailFixture(
              status: detailRequests >= 3 ? 'canceled' : 'pending',
            ),
          );
        },
      );
      await tester.pumpAndSettle();
      await _scrollTo(tester, 'cancel-submission');

      await tester.tap(find.byKey(const ValueKey('cancel-submission')));
      await tester.pumpAndSettle();
      expect(find.text('Batalkan pengajuan?'), findsOneWidget);
      expect(deleteRequests, 0);

      await tester.tap(find.byKey(const ValueKey('keep-submission')));
      await tester.pumpAndSettle();
      expect(deleteRequests, 0);

      await tester.tap(find.byKey(const ValueKey('cancel-submission')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-cancel-submission')));
      await tester.pumpAndSettle();

      expect(detailRequests, 3);
      expect(deleteRequests, 1);
      expect(find.text('Dibatalkan'), findsOneWidget);
      expect(find.text('Pengajuan berhasil dibatalkan.'), findsOneWidget);
      expect(find.byKey(const ValueKey('cancel-submission')), findsNothing);
      expect(find.byKey(const ValueKey('edit-submission')), findsNothing);
    },
  );

  testWidgets('does not cancel if latest backend status is no longer pending', (
    tester,
  ) async {
    var detailRequests = 0;
    var deleteRequests = 0;
    await _pumpDetail(
      tester,
      handler: (request) async {
        if (request.method == 'DELETE') {
          deleteRequests++;
          return http.Response('', 204);
        }
        detailRequests++;
        return _success(
          _detailFixture(
            status: detailRequests == 1 ? 'pending' : 'verified',
            actualWeight: detailRequests == 1 ? null : 1.8,
          ),
        );
      },
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'cancel-submission');
    await tester.tap(find.byKey(const ValueKey('cancel-submission')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-cancel-submission')));
    await tester.pumpAndSettle();

    expect(detailRequests, 2);
    expect(deleteRequests, 0);
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.text('Terverifikasi'), findsOneWidget);
    expect(find.byKey(const ValueKey('cancel-submission')), findsNothing);
  });

  testWidgets('pull-to-refresh reloads and replaces detail data', (
    tester,
  ) async {
    var requests = 0;
    await _pumpDetail(
      tester,
      handler: (request) async {
        requests++;
        return _success(_detailFixture(estimatedWeight: requests == 1 ? 2 : 5));
      },
    );
    await tester.pumpAndSettle();
    expect(find.text('2 kg'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(find.text('5 kg'), findsOneWidget);
  });

  testWidgets('ignores a stale response after a newer refresh response', (
    tester,
  ) async {
    final firstResponse = Completer<http.Response>();
    var requests = 0;
    await _pumpDetail(
      tester,
      handler: (request) {
        requests++;
        if (requests == 1) return firstResponse.future;
        return Future.value(_success(_detailFixture(estimatedWeight: 9)));
      },
    );
    await tester.pump();

    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(requests, 2);
    await _scrollTo(tester, 'submission-summary');
    expect(find.text('10 kg'), findsOneWidget);

    firstResponse.complete(_success(_detailFixture(estimatedWeight: 1)));
    await tester.pumpAndSettle();
    expect(find.text('10 kg'), findsOneWidget);
    expect(find.text('2 kg'), findsNothing);
  });
}
