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
import 'package:siloak_mobile/features/waste/data/waste_api_contract.dart';
import 'package:siloak_mobile/features/waste/presentation/waste_history_page.dart';
import 'package:siloak_mobile/features/waste/presentation/new_submission_page.dart';
import 'package:siloak_mobile/features/waste/presentation/waste_page.dart';

// These JSON responses are test fixtures only; they are not live API data.
Map<String, dynamic> _submissionFixture(
  String id,
  String status,
  String createdAt,
) => {
  'id': id,
  'status': status,
  'created_at': createdAt,
  'incentive_preference': 'wallet',
  'collection_point': {'id': '20', 'name': 'Titik Uji'},
  'items': [
    {
      'waste_type': {'id': '1', 'name': 'Kertas'},
      'estimated_weight': 2.5,
    },
  ],
};

List<Map<String, dynamic>> _submissionFixtures() => [
  _submissionFixture('11', 'pending', '2026-12-01T10:00:00Z'),
  _submissionFixture('12', 'verified', '2026-12-02T10:00:00Z'),
  _submissionFixture('13', 'canceled', '2026-12-03T10:00:00Z'),
  _submissionFixture('14', 'unrecognized', '2026-12-04T10:00:00Z'),
];

Future<void> _pumpWasteRoute(
  WidgetTester tester, {
  required Future<http.Response> Function(http.Request) handler,
  String initialLocation = '/waste',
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
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/waste',
        builder: (context, state) =>
            Scaffold(body: WastePage(apiClient: client)),
      ),
      GoRoute(
        path: '/waste/history',
        builder: (context, state) =>
            Scaffold(body: WasteHistoryPage(apiClient: client)),
      ),
      GoRoute(
        path: '/waste/new',
        builder: (context, state) => Scaffold(
          body: NewSubmissionPage(
            apiClient: client,
            returnSubmissionIdOnSuccess: state.extra == true,
          ),
        ),
      ),
      GoRoute(
        path: '/waste/:submissionId',
        builder: (context, state) => Scaffold(
          appBar: AppBar(leading: const BackButton()),
          body: Center(
            child: Text('Detail ${state.pathParameters['submissionId']}'),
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

http.Response _pageResponse(List<Map<String, dynamic>> results) =>
    http.Response(jsonEncode({'results': results}), 200);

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

Future<void> _scrollUpTo(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  final listView = find.byType(ListView).first;
  for (var attempt = 0; attempt < 20; attempt++) {
    if (target.evaluate().isNotEmpty) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      return;
    }
    await tester.drag(listView, const Offset(0, 400));
    await tester.pumpAndSettle();
  }
  fail('Widget with key "$key" did not appear while scrolling up.');
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'WastePage loads recent backend submissions and refreshes on return',
    (tester) async {
      var listRequests = 0;
      await _pumpWasteRoute(
        tester,
        handler: (request) async {
          if (request.url.path == '/api${WasteApiContract.submissionsPath}') {
            listRequests++;
            return _pageResponse(_submissionFixtures());
          }
          return http.Response('{}', 404);
        },
      );
      await tester.pumpAndSettle();

      expect(listRequests, 1);
      expect(find.text('Setoran terbaru'), findsOneWidget);
      expect(find.byKey(const ValueKey('submission-card-14')), findsOneWidget);
      await _scrollTo(tester, 'submission-card-13');
      expect(find.byKey(const ValueKey('submission-card-13')), findsOneWidget);
      await _scrollTo(tester, 'submission-card-12');
      expect(find.byKey(const ValueKey('submission-card-12')), findsOneWidget);
      expect(find.byKey(const ValueKey('submission-card-11')), findsNothing);

      await _scrollUpTo(tester, 'submission-card-14');
      await _scrollTo(tester, 'submission-card-14');
      await tester.tap(find.byKey(const ValueKey('submission-card-14')));
      await tester.pumpAndSettle();
      expect(find.text('Detail 14'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(listRequests, 2);
    },
  );

  testWidgets('refreshes WastePage after creating a submission', (
    tester,
  ) async {
    var listRequests = 0;
    await _pumpWasteRoute(
      tester,
      handler: (request) async {
        if (request.url.path == '/api${WasteApiContract.submissionsPath}' &&
            request.method == 'GET') {
          listRequests++;
          return _pageResponse(
            listRequests == 1
                ? []
                : [_submissionFixture('15', 'pending', '2026-12-09T10:00:00Z')],
          );
        }
        if (request.url.path == '/api${WasteApiContract.wasteTypesPath}') {
          return _pageResponse([
            {'id': '1', 'name': 'Kertas', 'price_per_kg': 2000},
          ]);
        }
        if (request.url.path ==
            '/api${WasteApiContract.collectionPointsPath}') {
          return _pageResponse([
            {'id': '20', 'name': 'Titik Uji'},
          ]);
        }
        if (request.method == 'POST') {
          return http.Response(
            jsonEncode(
              _submissionFixture('15', 'pending', '2026-12-09T10:00:00Z'),
            ),
            201,
          );
        }
        return http.Response('{}', 404);
      },
    );
    await tester.pumpAndSettle();
    expect(listRequests, 1);

    await tester.tap(find.byKey(const ValueKey('create-waste-submission')));
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'waste-type-1');
    await tester.tap(find.byKey(const ValueKey('waste-type-1')));
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'weight-1');
    await tester.enterText(find.byKey(const ValueKey('weight-1')), '2');
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'collection-point-20');
    await tester.tap(find.byKey(const ValueKey('collection-point-20')));
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submit-waste');
    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pumpAndSettle();

    expect(find.text('Detail 15'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(listRequests, 3);
    await _scrollTo(tester, 'submission-card-15');
    expect(find.byKey(const ValueKey('submission-card-15')), findsOneWidget);
  });

  testWidgets('WastePage presents retry and empty states without sample data', (
    tester,
  ) async {
    var requests = 0;
    await _pumpWasteRoute(
      tester,
      handler: (request) async {
        if (request.url.path == '/api${WasteApiContract.submissionsPath}') {
          requests++;
          if (requests == 1) {
            return http.Response('{"detail":"Coba lagi."}', 500);
          }
          return _pageResponse([]);
        }
        return http.Response('{}', 404);
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('Setoran gagal dimuat'), findsOneWidget);
    final retry = find.byKey(const ValueKey('retry-waste-submissions'));
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(find.text('Belum ada setoran'), findsOneWidget);
    expect(find.byKey(const ValueKey('submission-card-11')), findsNothing);
  });

  testWidgets('history filters by status and refreshes after opening details', (
    tester,
  ) async {
    var historyRequests = 0;
    await _pumpWasteRoute(
      tester,
      initialLocation: '/waste/history',
      handler: (request) async {
        if (request.url.path ==
            '/api${WasteApiContract.submissionHistoryPath}') {
          historyRequests++;
          return _pageResponse(_submissionFixtures());
        }
        return http.Response('{}', 404);
      },
    );
    await tester.pumpAndSettle();

    expect(historyRequests, 1);
    await _scrollTo(tester, 'submission-card-11');
    expect(find.byKey(const ValueKey('submission-card-11')), findsOneWidget);
    await _scrollUpTo(tester, 'history-filter-verified');
    await tester.tap(find.byKey(const ValueKey('history-filter-verified')));
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submission-card-12');
    expect(find.byKey(const ValueKey('submission-card-12')), findsOneWidget);
    expect(find.byKey(const ValueKey('submission-card-11')), findsNothing);
    expect(find.byKey(const ValueKey('submission-card-13')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('submission-card-12')));
    await tester.pumpAndSettle();
    expect(find.text('Detail 12'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(historyRequests, 2);
  });

  testWidgets('history shows loading state while the backend responds', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    await _pumpWasteRoute(
      tester,
      initialLocation: '/waste/history',
      handler: (request) => response.future,
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('waste-history-loading')), findsOneWidget);
    response.complete(_pageResponse([]));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada riwayat setoran'), findsOneWidget);
  });

  testWidgets('history has an error state and can retry', (tester) async {
    var requests = 0;
    await _pumpWasteRoute(
      tester,
      initialLocation: '/waste/history',
      handler: (request) async {
        if (request.url.path ==
            '/api${WasteApiContract.submissionHistoryPath}') {
          requests++;
          if (requests == 1) {
            return http.Response('{"detail":"Riwayat gagal."}', 500);
          }
          return _pageResponse(_submissionFixtures());
        }
        return http.Response('{}', 404);
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('Riwayat gagal dimuat'), findsOneWidget);
    final retry = find.byKey(const ValueKey('retry-waste-history'));
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(find.text('Setoran #14'), findsOneWidget);
  });

  testWidgets('history loads next page and keeps newest-first ordering', (
    tester,
  ) async {
    final requests = <Uri>[];
    await _pumpWasteRoute(
      tester,
      initialLocation: '/waste/history',
      handler: (request) async {
        requests.add(request.url);
        if (request.url.path ==
            '/api${WasteApiContract.submissionHistoryPath}') {
          if (request.url.queryParameters['page'] == '2') {
            return http.Response(
              jsonEncode({
                'count': 2,
                'next': null,
                'results': [
                  _submissionFixture('40', 'pending', '2026-12-01T10:00:00Z'),
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'count': 2,
              'next':
                  'https://test.invalid/api${WasteApiContract.submissionHistoryPath}?page=2',
              'results': [
                _submissionFixture('41', 'verified', '2026-12-02T10:00:00Z'),
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      },
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('submission-card-41')), findsOneWidget);

    await _scrollTo(tester, 'load-more-waste-history');
    await tester.tap(find.byKey(const ValueKey('load-more-waste-history')));
    await tester.pumpAndSettle();

    expect(requests, hasLength(2));
    expect(requests.last.queryParameters['page'], '2');
    expect(find.byKey(const ValueKey('submission-card-40')), findsOneWidget);
    final newerTop = tester.getTopLeft(
      find.byKey(const ValueKey('submission-card-41')),
    );
    final olderTop = tester.getTopLeft(
      find.byKey(const ValueKey('submission-card-40')),
    );
    expect(newerTop.dy, lessThan(olderTop.dy));
    expect(find.byKey(const ValueKey('load-more-waste-history')), findsNothing);
  });

  testWidgets('history retries a failed next-page request', (tester) async {
    var pageTwoRequests = 0;
    await _pumpWasteRoute(
      tester,
      initialLocation: '/waste/history',
      handler: (request) async {
        if (request.url.path ==
            '/api${WasteApiContract.submissionHistoryPath}') {
          if (request.url.queryParameters['page'] == '2') {
            pageTwoRequests++;
            if (pageTwoRequests == 1) {
              return http.Response('{"detail":"Coba lagi."}', 500);
            }
            return _pageResponse([
              _submissionFixture('42', 'pending', '2026-12-01T10:00:00Z'),
            ]);
          }
          return http.Response(
            jsonEncode({
              'next':
                  'https://test.invalid/api${WasteApiContract.submissionHistoryPath}?page=2',
              'results': [
                _submissionFixture('43', 'pending', '2026-12-02T10:00:00Z'),
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      },
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'load-more-waste-history');
    await tester.tap(find.byKey(const ValueKey('load-more-waste-history')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Server sedang bermasalah'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('retry-waste-history-more')));
    await tester.pumpAndSettle();

    expect(pageTwoRequests, 2);
    expect(find.byKey(const ValueKey('submission-card-42')), findsOneWidget);
  });
}
