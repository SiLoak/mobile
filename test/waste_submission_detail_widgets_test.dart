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
  'incentive_allocation': preference,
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
      'waste_type': {'id': '3', 'name': 'Kertas', 'rate_per_kg': 2000},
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
    baseUri: Uri.parse('https://test.invalid'),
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
    final requests = <http.Request>[];
    await _pumpDetail(
      tester,
      handler: (value) async {
        requests.add(value);
        return _success(_detailFixture());
      },
    );
    await tester.pumpAndSettle();

    expect(requests, hasLength(1));
    expect(requests.single.method, 'GET');
    expect(requests.single.url.path, '/api/v1/waste/submissions/31/');
    expect(requests.single.headers['Authorization'], 'Bearer fixture-token');
    expect(find.text('Setoran #31'), findsOneWidget);
    expect(find.text('Menunggu Penimbangan'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == 'Status: Menunggu Penimbangan',
      ),
      findsOneWidget,
    );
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
    expect(find.text('Insentif aktual'), findsNothing);
    expect(find.text('Insentif akhir terverifikasi'), findsNothing);
    expect(find.text('Rp 0'), findsNothing);
    await _scrollTo(tester, 'edit-submission');
    expect(find.byKey(const ValueKey('edit-submission')), findsOneWidget);
    expect(find.byKey(const ValueKey('cancel-submission')), findsOneWidget);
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

  testWidgets('handles authentication, network, and malformed detail retries', (
    tester,
  ) async {
    var requests = 0;
    await _pumpDetail(
      tester,
      handler: (request) async {
        requests++;
        if (requests == 1) return http.Response('{"detail":"expired"}', 401);
        if (requests == 2) {
          throw http.ClientException('fixture network failure');
        }
        return http.Response('<html>sign in</html>', 200);
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('Detail setoran gagal dimuat'), findsOneWidget);
    expect(
      find.text('Sesi masuk telah berakhir. Silakan masuk kembali.'),
      findsOneWidget,
    );
    expect(find.text('Setoran #31'), findsNothing);
    expect(find.byKey(const ValueKey('edit-submission')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('retry-submission-detail')));
    await tester.pumpAndSettle();
    expect(
      find.text('Tidak dapat terhubung ke server. Periksa koneksi internet.'),
      findsOneWidget,
    );
    expect(find.text('Setoran #31'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('retry-submission-detail')));
    await tester.pumpAndSettle();
    expect(find.text('Format respons server tidak valid.'), findsOneWidget);
    expect(find.text('Setoran #31'), findsNothing);
    expect(find.byKey(const ValueKey('edit-submission')), findsNothing);
    expect(requests, 3);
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
      baseUri: Uri.parse('https://test.invalid'),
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
    expect(find.byKey(const ValueKey('cancel-submission')), findsNothing);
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
    expect(find.byKey(const ValueKey('cancel-submission')), findsNothing);
    expect(find.text('Batalkan'), findsNothing);
    expect(find.text('Insentif akhir terverifikasi'), findsNothing);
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
    expect(find.byKey(const ValueKey('cancel-submission')), findsNothing);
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

  testWidgets('refreshes authoritative status and verified values', (
    tester,
  ) async {
    var requests = 0;
    await _pumpDetail(
      tester,
      handler: (request) async {
        requests++;
        return _success(
          _detailFixture(
            status: requests == 1 ? 'pending' : 'verified',
            actualWeight: requests == 1 ? null : 1.5,
            finalIncentive: requests == 1 ? null : 2750,
          ),
        );
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('Menunggu Penimbangan'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();

    expect(requests, 2);
    expect(find.text('Terverifikasi'), findsOneWidget);
    expect(find.text('1.5 kg'), findsOneWidget);
    await _scrollTo(tester, 'submission-summary');
    expect(find.text('Insentif akhir terverifikasi'), findsOneWidget);
    expect(find.text('Rp 2.750'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('edit-submission')), findsNothing);
    expect(find.byKey(const ValueKey('cancel-submission')), findsNothing);
  });

  testWidgets('retains existing detail when refresh fails and can recover', (
    tester,
  ) async {
    var requests = 0;
    await _pumpDetail(
      tester,
      handler: (request) async {
        requests++;
        if (requests == 2) return http.Response('', 503);
        return _success(_detailFixture(estimatedWeight: requests == 3 ? 5 : 2));
      },
    );
    await tester.pumpAndSettle();
    expect(find.text('2 kg'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(find.text('2 kg'), findsOneWidget);
    expect(
      find.textContaining('Pembaruan gagal: Server sedang bermasalah.'),
      findsOneWidget,
    );
    expect(find.text('Pengajuan tidak ditemukan'), findsNothing);

    await tester.tap(find.byTooltip('Coba muat ulang'));
    await tester.pumpAndSettle();
    expect(requests, 3);
    expect(find.text('5 kg'), findsOneWidget);
    expect(find.textContaining('Pembaruan gagal:'), findsNothing);
  });

  testWidgets('reloads details after returning from edit route', (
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
    expect(requests, 1);
    await _scrollTo(tester, 'edit-submission');
    await tester.tap(find.byKey(const ValueKey('edit-submission')));
    await tester.pumpAndSettle();
    expect(find.text('Edit 31'), findsOneWidget);

    await tester.tap(find.text('Edit 31'));
    await tester.pumpAndSettle();

    expect(requests, 2);
    await tester.drag(find.byType(ListView), const Offset(0, 1000));
    await tester.pumpAndSettle();
    expect(find.text('Setoran #31'), findsOneWidget);
    await _scrollTo(tester, 'submission-summary');
    expect(find.text('5 kg'), findsOneWidget);
  });

  testWidgets('does not update detail state after disposal during loading', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    await _pumpDetail(tester, handler: (request) => response.future);
    await tester.pump();

    await tester.pumpWidget(const SizedBox.shrink());
    response.complete(_success(_detailFixture()));
    await tester.pumpAndSettle();
  });

  testWidgets('does not update detail state after disposal during refresh', (
    tester,
  ) async {
    final refreshResponse = Completer<http.Response>();
    var requests = 0;
    await _pumpDetail(
      tester,
      handler: (request) async {
        requests++;
        if (requests == 1) return _success(_detailFixture());
        return refreshResponse.future;
      },
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(requests, 2);

    await tester.pumpWidget(const SizedBox.shrink());
    refreshResponse.complete(_success(_detailFixture(status: 'verified')));
    await tester.pumpAndSettle();
  });

  testWidgets('renders long multi-item verified details on a narrow viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const longTypeName =
        'Kardus dan kemasan kertas tebal yang telah dipilah secara terperinci';
    const longPointName =
        'Titik Pengumpulan Sampah Terpilah Kecamatan Pasar Minggu Jakarta Selatan';
    await _pumpDetail(
      tester,
      handler: (request) async => _success({
        'id': '31',
        'status': 'verified',
        'incentive_allocation': 'donation',
        'estimated_weight': '4.00',
        'actual_weight': '3.40',
        'estimated_reward': '20000.00',
        'actual_reward': '17000.00',
        'collection_point': {'id': '8', 'name': longPointName},
        'items': [
          {
            'waste_type': {'id': '3', 'name': longTypeName},
            'estimated_weight': '2.00',
            'actual_weight': '1.80',
            'estimated_subtotal': '10000.00',
            'actual_subtotal': '9000.00',
          },
          {
            'waste_type': {'id': '4', 'name': 'Kaca'},
            'estimated_weight': '1.50',
            'actual_weight': '1.20',
            'estimated_subtotal': '7500.00',
            'actual_subtotal': '6000.00',
          },
          {
            'waste_type': {'id': '5', 'name': 'Logam'},
            'estimated_weight': '0.50',
            'actual_weight': '0.40',
            'estimated_subtotal': '2500.00',
            'actual_subtotal': '2000.00',
          },
        ],
      }),
    );
    await tester.pumpAndSettle();

    await _scrollTo(tester, 'submission-collection-point');
    expect(find.text(longPointName), findsOneWidget);
    await _scrollTo(tester, 'submission-items');
    expect(find.text(longTypeName), findsOneWidget);
    expect(find.text('Kaca'), findsOneWidget);
    expect(find.text('Logam'), findsOneWidget);
    expect(find.text('Berat aktual'), findsNWidgets(3));
    await _scrollTo(tester, 'submission-summary');
    expect(find.text('4 kg'), findsOneWidget);
    expect(find.text('3.4 kg'), findsOneWidget);
    expect(find.text('Rp 20.000'), findsOneWidget);
    expect(find.text('Rp 17.000'), findsOneWidget);
    expect(
      find.textContaining(
        'Status penyaluran saldo atau donasi tidak dikonfirmasi',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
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

  testWidgets('keeps a failed cancellation actionable and allows a retry', (
    tester,
  ) async {
    var detailRequests = 0;
    var deleteRequests = 0;
    await _pumpDetail(
      tester,
      handler: (request) async {
        if (request.method == 'DELETE') {
          deleteRequests++;
          return deleteRequests == 1
              ? http.Response('', 503)
              : http.Response('', 204);
        }
        detailRequests++;
        return _success(
          _detailFixture(status: detailRequests >= 4 ? 'canceled' : 'pending'),
        );
      },
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'cancel-submission');

    await tester.tap(find.byKey(const ValueKey('cancel-submission')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-cancel-submission')));
    await tester.pumpAndSettle();

    expect(deleteRequests, 1);
    expect(
      find.text('Server sedang bermasalah. Coba lagi nanti.'),
      findsOneWidget,
    );
    expect(find.text('Dibatalkan'), findsNothing);
    expect(find.byKey(const ValueKey('cancel-submission')), findsOneWidget);

    await _scrollTo(tester, 'cancel-submission');
    await tester.tap(find.byKey(const ValueKey('cancel-submission')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-cancel-submission')));
    await tester.pumpAndSettle();

    expect(deleteRequests, 2);
    expect(detailRequests, 4);
    expect(find.text('Dibatalkan'), findsOneWidget);
    expect(find.text('Pengajuan berhasil dibatalkan.'), findsOneWidget);
    expect(find.byKey(const ValueKey('cancel-submission')), findsNothing);
  });

  testWidgets('rechecks status after an ambiguous cancellation failure', (
    tester,
  ) async {
    var detailRequests = 0;
    var deleteRequests = 0;
    await _pumpDetail(
      tester,
      handler: (request) async {
        if (request.method == 'DELETE') {
          deleteRequests++;
          throw http.ClientException('fixture response lost');
        }
        detailRequests++;
        return _success(
          _detailFixture(status: detailRequests >= 3 ? 'canceled' : 'pending'),
        );
      },
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'cancel-submission');
    await tester.tap(find.byKey(const ValueKey('cancel-submission')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-cancel-submission')));
    await tester.pumpAndSettle();

    expect(deleteRequests, 1);
    expect(
      find.text('Tidak dapat terhubung ke server. Periksa koneksi internet.'),
      findsOneWidget,
    );
    expect(find.text('Pengajuan berhasil dibatalkan.'), findsNothing);

    await _scrollTo(tester, 'cancel-submission');
    await tester.tap(find.byKey(const ValueKey('cancel-submission')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-cancel-submission')));
    await tester.pumpAndSettle();

    expect(detailRequests, 3);
    expect(deleteRequests, 1);
    expect(find.text('Dibatalkan'), findsOneWidget);
    expect(
      find.text(
        'Status pengajuan berubah. Pembatalan tidak dapat dilanjutkan.',
      ),
      findsOneWidget,
    );
    expect(find.text('Pengajuan berhasil dibatalkan.'), findsNothing);
    expect(find.byKey(const ValueKey('cancel-submission')), findsNothing);
  });

  testWidgets('prevents duplicate cancellation while DELETE is in progress', (
    tester,
  ) async {
    final deleteResponse = Completer<http.Response>();
    var deleteRequests = 0;
    var detailRequests = 0;
    await _pumpDetail(
      tester,
      handler: (request) {
        if (request.method == 'DELETE') {
          deleteRequests++;
          return deleteResponse.future;
        }
        detailRequests++;
        return Future.value(
          _success(
            _detailFixture(
              status: detailRequests >= 3 ? 'canceled' : 'pending',
            ),
          ),
        );
      },
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'cancel-submission');
    await tester.tap(find.byKey(const ValueKey('cancel-submission')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-cancel-submission')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(deleteRequests, 1);
    final cancelButton = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey('cancel-submission')),
    );
    expect(cancelButton.onPressed, isNull);
    expect(find.text('Memproses...'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cancel-submission')));
    await tester.pump();
    expect(deleteRequests, 1);

    deleteResponse.complete(http.Response('', 204));
    await tester.pumpAndSettle();

    expect(deleteRequests, 1);
    expect(detailRequests, 3);
    expect(find.text('Dibatalkan'), findsOneWidget);
  });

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
