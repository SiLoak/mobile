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
import 'package:siloak_mobile/features/waste/presentation/new_submission_page.dart';

// These JSON responses are test fixtures only; they are not live API data.
List<Map<String, dynamic>> _wasteTypeFixtures({int count = 2}) => List.generate(
  count,
  (index) => {
    'id': '${index + 1}',
    'name': 'Barang ${index + 1}',
    'category': index.isEven ? 'Daur ulang' : 'Organik',
    'description': 'Deskripsi barang ${index + 1}',
    'rate_per_kg': 4000 + index * 1000,
  },
);

Map<String, dynamic> _pointFixture() => {
  'id': '20',
  'name': 'Titik Uji',
  'address': 'Jl. Contoh No. 1',
  'operating_hours': '08.00-16.00',
  'latitude': -6.2,
  'longitude': 106.8,
};

Map<String, dynamic> _createdSubmissionFixture({String? id = '55'}) => {
  'id': ?id,
  'status': 'pending',
  'incentive_allocation': 'wallet',
  'collection_point': {'id': '20', 'name': 'Titik Uji'},
  'items': [
    {
      'waste_type': {'id': '1', 'name': 'Barang 1', 'rate_per_kg': 4000},
      'estimated_weight': 2.5,
    },
  ],
};

Future<void> _pumpSubmissionPage(
  WidgetTester tester, {
  required Future<http.Response> Function(http.Request) handler,
  GoRouter? router,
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

  final appRouter =
      router ??
      GoRouter(
        initialLocation: '/waste/new',
        routes: [
          GoRoute(
            path: '/waste/new',
            builder: (context, state) =>
                Scaffold(body: NewSubmissionPage(apiClient: client)),
          ),
          GoRoute(
            path: '/waste/:submissionId',
            builder: (context, state) => Scaffold(
              body: Center(
                child: Text('Detail ${state.pathParameters['submissionId']}'),
              ),
            ),
          ),
          GoRoute(
            path: '/waste',
            builder: (context, state) =>
                const Scaffold(body: Center(child: Text('Halaman Setor Loak'))),
          ),
        ],
      );
  addTearDown(appRouter.dispose);
  await tester.pumpWidget(
    MaterialApp.router(
      theme: ThemeData(useMaterial3: true),
      routerConfig: appRouter,
    ),
  );
}

Future<http.Response> _fixtureHandler(http.Request request) async {
  if (request.url.path == WasteApiContract.wasteTypesPath) {
    return http.Response(jsonEncode({'results': _wasteTypeFixtures()}), 200);
  }
  if (request.url.path == WasteApiContract.collectionPointsPath) {
    return http.Response(
      jsonEncode({
        'results': [_pointFixture()],
      }),
      200,
    );
  }
  if (request.method == 'POST') {
    return http.Response(jsonEncode(_createdSubmissionFixture()), 201);
  }
  return http.Response('{}', 200);
}

Future<void> _scrollTo(
  WidgetTester tester,
  String key, {
  double delta = 300,
}) async {
  final target = find.byKey(ValueKey(key));
  final listView = find.byType(ListView).first;
  for (var attempt = 0; attempt < 20; attempt++) {
    if (target.evaluate().isNotEmpty) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      return;
    }
    await tester.drag(listView, Offset(0, delta > 0 ? -delta : delta.abs()));
    await tester.pumpAndSettle();
  }
  fail('Widget with key "$key" did not appear while scrolling.');
}

Future<void> _scrollInnerList(
  WidgetTester tester,
  String listKey,
  String targetKey,
) async {
  final inner = find.byKey(ValueKey(listKey));
  final target = find.byKey(ValueKey(targetKey));
  for (var attempt = 0; attempt < 40; attempt++) {
    final innerRect = tester.getRect(inner);
    if (target.evaluate().isNotEmpty) {
      final center = tester.getCenter(target);
      if (center.dy > innerRect.top + 1 && center.dy < innerRect.bottom - 1) {
        return;
      }
      await tester.drag(
        inner,
        Offset(0, center.dy < innerRect.top ? 120 : -120),
      );
    } else {
      await tester.drag(inner, const Offset(0, -120));
    }
    await tester.pumpAndSettle();
  }
  fail('Widget with key "$targetKey" did not become visible in "$listKey".');
}

Future<void> _completeValidForm(WidgetTester tester) async {
  await _scrollTo(tester, 'waste-type-1');
  await tester.tap(find.byKey(const ValueKey('waste-type-1')));
  await tester.pumpAndSettle();

  await _scrollTo(tester, 'weight-1');
  await tester.enterText(find.byKey(const ValueKey('weight-1')), '2,5');
  await tester.pumpAndSettle();

  await _scrollTo(tester, 'collection-point-20');
  await tester.tap(find.byKey(const ValueKey('collection-point-20')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows catalog loading state then catalog data', (tester) async {
    final catalogResponse = Completer<http.Response>();
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.url.path == WasteApiContract.wasteTypesPath) {
          return catalogResponse.future;
        }
        return _fixtureHandler(request);
      },
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    catalogResponse.complete(
      http.Response(jsonEncode({'results': _wasteTypeFixtures()}), 200),
    );
    await tester.pumpAndSettle();
    expect(find.text('Barang 1'), findsOneWidget);
    expect(find.text('Daur ulang'), findsOneWidget);
    expect(find.text('Deskripsi barang 1'), findsOneWidget);
    expect(find.text('Rp 4.000 per kg'), findsOneWidget);
  });

  testWidgets('shows empty catalog and point states without sample data', (
    tester,
  ) async {
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.url.path == WasteApiContract.wasteTypesPath) {
          return http.Response('[]', 200);
        }
        if (request.url.path ==
            WasteApiContract.collectionPointsPath) {
          return http.Response('[]', 200);
        }
        return _fixtureHandler(request);
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('Katalog belum tersedia'), findsOneWidget);
    await _scrollTo(tester, 'empty-collection-points');
    expect(find.text('Belum ada titik pengumpulan'), findsOneWidget);
    await _scrollTo(tester, 'submit-waste');
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('submit-waste')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('shows catalog error and retries loading', (tester) async {
    var catalogRequests = 0;
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.url.path == WasteApiContract.wasteTypesPath) {
          catalogRequests++;
          if (catalogRequests == 1) {
            return http.Response('{"detail":"Gagal memuat katalog."}', 500);
          }
        }
        return _fixtureHandler(request);
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('Jenis barang gagal dimuat'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('retry-waste-types')));
    await tester.pumpAndSettle();
    expect(catalogRequests, 2);
    expect(find.text('Barang 1'), findsOneWidget);
  });

  testWidgets('shows collection point error and retries loading', (
    tester,
  ) async {
    var pointRequests = 0;
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.url.path ==
            WasteApiContract.collectionPointsPath) {
          pointRequests++;
          if (pointRequests == 1) {
            return http.Response('{"detail":"Gagal memuat titik."}', 500);
          }
        }
        return _fixtureHandler(request);
      },
    );
    await tester.pumpAndSettle();

    await _scrollTo(tester, 'retry-collection-points');
    expect(find.text('Titik pengumpulan gagal dimuat'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('retry-collection-points')));
    await tester.pumpAndSettle();
    expect(pointRequests, 2);
    await _scrollTo(tester, 'collection-point-20', delta: -300);
    expect(find.text('Titik Uji'), findsOneWidget);
  });

  testWidgets('prevents duplicate selections and limits selection to six', (
    tester,
  ) async {
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.url.path == WasteApiContract.wasteTypesPath) {
          return http.Response(
            jsonEncode({'results': _wasteTypeFixtures(count: 7)}),
            200,
          );
        }
        return _fixtureHandler(request);
      },
    );
    await tester.pumpAndSettle();

    await _scrollTo(tester, 'waste-type-1');
    await tester.tap(find.byKey(const ValueKey('waste-type-1')));
    await tester.pumpAndSettle();
    expect(find.text('Sudah dipilih'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('waste-type-1')));
    await tester.pumpAndSettle();
    expect(find.text('Sudah dipilih'), findsOneWidget);

    for (var id = 2; id <= 6; id++) {
      await _scrollInnerList(tester, 'waste-type-list', 'waste-type-$id');
      await tester.tap(find.byKey(ValueKey('waste-type-$id')));
      await tester.pumpAndSettle();
    }

    await _scrollInnerList(tester, 'waste-type-list', 'waste-type-7');
    await tester.tap(find.byKey(const ValueKey('waste-type-7')));
    await tester.pumpAndSettle();
    expect(
      find.text('Maksimal enam jenis barang per setoran.'),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('waste-type-7')),
        matching: find.text('Sudah dipilih'),
      ),
      findsNothing,
    );
  });

  testWidgets('validates decimal weight and updates summary totals', (
    tester,
  ) async {
    await _pumpSubmissionPage(tester, handler: _fixtureHandler);
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'waste-type-1');
    await tester.tap(find.byKey(const ValueKey('waste-type-1')));
    await tester.pumpAndSettle();

    await _scrollTo(tester, 'weight-1');
    await tester.enterText(find.byKey(const ValueKey('weight-1')), '0');
    await tester.pumpAndSettle();
    expect(find.text('Berat harus lebih dari nol.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('weight-1')), '2,5');
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submission-summary');
    expect(find.text('2.5 kg'), findsNWidgets(2));
    expect(find.text('Rp 10.000'), findsOneWidget);
  });

  testWidgets('selects one collection point and donation preference', (
    tester,
  ) async {
    await _pumpSubmissionPage(tester, handler: _fixtureHandler);
    await tester.pumpAndSettle();

    await _scrollTo(tester, 'collection-point-20');
    expect(find.text('Jl. Contoh No. 1'), findsOneWidget);
    expect(find.text('Jam operasional: 08.00-16.00'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('collection-point-20')));

    await _scrollTo(tester, 'preference-donation');
    await tester.tap(find.byKey(const ValueKey('preference-donation')));
    await tester.pumpAndSettle();
    expect(find.text('Donasikan insentif'), findsWidgets);
    await _scrollTo(tester, 'submit-waste');
    expect(find.text('Donasikan'), findsOneWidget);
  });

  testWidgets('disables submission while form is invalid', (tester) async {
    await _pumpSubmissionPage(tester, handler: _fixtureHandler);
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submit-waste');

    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('submit-waste')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('submits a valid draft and navigates to returned detail ID', (
    tester,
  ) async {
    var submittedBody = <String, dynamic>{};
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.method == 'POST') {
          submittedBody = jsonDecode(request.body) as Map<String, dynamic>;
        }
        return _fixtureHandler(request);
      },
    );
    await tester.pumpAndSettle();
    await _completeValidForm(tester);
    await _scrollTo(tester, 'submit-waste');

    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pumpAndSettle();

    expect(submittedBody['collection_point'], '20');
    expect(submittedBody['items'], [
      {'waste_type': '1', 'estimated_weight': 2.5},
    ]);
    expect(find.text('Detail 55'), findsOneWidget);
  });

  testWidgets('preserves form input and displays backend error on failure', (
    tester,
  ) async {
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.method == 'POST') {
          return http.Response(
            jsonEncode({'detail': 'Titik pengumpulan sedang tutup.'}),
            400,
          );
        }
        return _fixtureHandler(request);
      },
    );
    await tester.pumpAndSettle();
    await _completeValidForm(tester);
    await _scrollTo(tester, 'submit-waste');
    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pumpAndSettle();

    await _scrollTo(tester, 'weight-1', delta: -300);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('weight-1')))
          .controller
          ?.text,
      '2,5',
    );
    await _scrollTo(tester, 'submit-waste');
    expect(find.text('Titik pengumpulan sedang tutup.'), findsOneWidget);
  });

  testWidgets(
    'prevents duplicate submission requests while request is pending',
    (tester) async {
      final submitResponse = Completer<http.Response>();
      var submissionRequests = 0;
      await _pumpSubmissionPage(
        tester,
        handler: (request) async {
          if (request.method == 'POST') {
            submissionRequests++;
            return submitResponse.future;
          }
          return _fixtureHandler(request);
        },
      );
      await tester.pumpAndSettle();
      await _completeValidForm(tester);
      await _scrollTo(tester, 'submit-waste');

      await tester.tap(find.byKey(const ValueKey('submit-waste')));
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('submit-waste')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const ValueKey('submit-waste')));
      expect(submissionRequests, 1);

      submitResponse.complete(
        http.Response(jsonEncode(_createdSubmissionFixture()), 201),
      );
      await tester.pumpAndSettle();
      expect(find.text('Detail 55'), findsOneWidget);
    },
  );

  testWidgets('returns to waste page when successful response has no ID', (
    tester,
  ) async {
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.method == 'POST') return http.Response('', 204);
        return _fixtureHandler(request);
      },
    );
    await tester.pumpAndSettle();
    await _completeValidForm(tester);
    await _scrollTo(tester, 'submit-waste');
    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pumpAndSettle();

    expect(find.text('Halaman Setor Loak'), findsOneWidget);
    expect(find.text('Pengajuan setoran berhasil dikirim.'), findsOneWidget);
  });
}
