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
import 'package:siloak_mobile/features/waste/domain/collection_point.dart';
import 'package:siloak_mobile/features/waste/domain/incentive_preference.dart';
import 'package:siloak_mobile/features/waste/domain/submission_draft.dart';
import 'package:siloak_mobile/features/waste/domain/submission_item.dart';
import 'package:siloak_mobile/features/waste/domain/waste_type.dart';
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
  SubmissionDraft? initialDraft,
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
            builder: (context, state) => Scaffold(
              body: NewSubmissionPage(
                apiClient: client,
                initialDraft: initialDraft,
              ),
            ),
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

  testWidgets(
    'does not update state after pending catalog requests are disposed',
    (tester) async {
      final catalogResponse = Completer<http.Response>();
      final pointResponse = Completer<http.Response>();
      await _pumpSubmissionPage(
        tester,
        handler: (request) async {
          if (request.url.path == WasteApiContract.wasteTypesPath) {
            return catalogResponse.future;
          }
          return pointResponse.future;
        },
      );
      await tester.pump();

      await tester.pumpWidget(const SizedBox.shrink());
      catalogResponse.complete(
        http.Response(jsonEncode({'results': _wasteTypeFixtures()}), 200),
      );
      pointResponse.complete(
        http.Response(
          jsonEncode({
            'results': [_pointFixture()],
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();
    },
  );

  testWidgets('shows empty catalog and point states without sample data', (
    tester,
  ) async {
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.url.path == WasteApiContract.wasteTypesPath) {
          return http.Response('[]', 200);
        }
        if (request.url.path == WasteApiContract.collectionPointsPath) {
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
        if (request.url.path == WasteApiContract.collectionPointsPath) {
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
    expect(find.text('Titik Uji'), findsWidgets);
  });

  testWidgets('keeps form disabled after a partial load failure until retry', (
    tester,
  ) async {
    final catalogRetry = Completer<http.Response>();
    var catalogRequests = 0;
    final initialDraft = SubmissionDraft(
      items: [
        SubmissionItem(
          wasteTypeId: '1',
          wasteType: const WasteType(id: '1', name: 'Barang 1', pricePerKg: 4),
          estimatedWeightKg: 2,
        ),
      ],
      collectionPoint: const CollectionPoint(id: '20', name: 'Titik Uji'),
      incentivePreference: IncentivePreference.wallet,
    );

    await _pumpSubmissionPage(
      tester,
      initialDraft: initialDraft,
      handler: (request) async {
        if (request.url.path == WasteApiContract.wasteTypesPath) {
          catalogRequests++;
          return catalogRequests == 1
              ? http.Response('{"detail":"Katalog tidak tersedia."}', 503)
              : catalogRetry.future;
        }
        return _fixtureHandler(request);
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('Jenis barang gagal dimuat'), findsOneWidget);
    await _scrollTo(tester, 'collection-point-20');
    expect(find.text('Titik Uji'), findsWidgets);
    await _scrollTo(tester, 'submit-waste');
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('submit-waste')))
          .onPressed,
      isNull,
    );

    await _scrollTo(tester, 'retry-waste-types', delta: -300);
    await tester.tap(find.byKey(const ValueKey('retry-waste-types')));
    await tester.pump();
    await _scrollTo(tester, 'submit-waste');
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('submit-waste')))
          .onPressed,
      isNull,
    );

    catalogRetry.complete(
      http.Response(jsonEncode({'results': _wasteTypeFixtures()}), 200),
    );
    await tester.pumpAndSettle();

    expect(catalogRequests, 2);
    await _scrollTo(tester, 'submit-waste');
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('submit-waste')))
          .onPressed,
      isNotNull,
    );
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
      await _scrollTo(tester, 'waste-type-$id');
      await tester.tap(find.byKey(ValueKey('waste-type-$id')));
      await tester.pumpAndSettle();
    }

    await _scrollTo(tester, 'waste-type-7');
    await tester.tap(find.byKey(const ValueKey('waste-type-7')));
    await tester.pumpAndSettle();
    expect(
      find.text('Maksimal enam jenis barang per setoran.'),
      findsOneWidget,
    );
    expect(find.text('Sudah dipilih'), findsNWidgets(6));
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

  testWidgets(
    'preserves negative input for validation and accepts tiny positive weight',
    (tester) async {
      await _pumpSubmissionPage(tester, handler: _fixtureHandler);
      await tester.pumpAndSettle();
      await _scrollTo(tester, 'waste-type-1');
      await tester.tap(find.byKey(const ValueKey('waste-type-1')));
      await tester.pumpAndSettle();

      await _scrollTo(tester, 'weight-1');
      await tester.enterText(find.byKey(const ValueKey('weight-1')), '-2');
      await tester.pumpAndSettle();

      final weightField = tester.widget<TextField>(
        find.byKey(const ValueKey('weight-1')),
      );
      expect(weightField.controller?.text, '-2');
      expect(find.text('Berat harus lebih dari nol.'), findsOneWidget);
      await _scrollTo(tester, 'submit-waste');
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('submit-waste')))
            .onPressed,
        isNull,
      );

      await _scrollTo(tester, 'weight-1', delta: -300);
      await tester.enterText(find.byKey(const ValueKey('weight-1')), '0,0001');
      await tester.pumpAndSettle();
      expect(find.text('Berat harus lebih dari nol.'), findsNothing);
      await _scrollTo(tester, 'submission-summary');
      expect(find.text('0.0001 kg'), findsNWidgets(2));
    },
  );

  testWidgets('search preserves selections and removing an item frees a slot', (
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

    await _scrollTo(tester, 'waste-type-search', delta: -300);
    await tester.enterText(
      find.byKey(const ValueKey('waste-type-search')),
      'Barang 1',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('waste-type-1')));
    await tester.pumpAndSettle();

    await _scrollTo(tester, 'waste-type-search');
    await tester.enterText(
      find.byKey(const ValueKey('waste-type-search')),
      'Barang 2',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('waste-type-2')));
    await tester.pumpAndSettle();

    await _scrollTo(tester, 'waste-type-search');
    await tester.enterText(
      find.byKey(const ValueKey('waste-type-search')),
      'Barang 1',
    );
    await tester.pumpAndSettle();
    expect(find.text('Sudah dipilih'), findsOneWidget);

    await _scrollTo(tester, 'remove-waste-1');
    await tester.tap(find.byKey(const ValueKey('remove-waste-1')));
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'waste-type-search', delta: -300);
    await tester.enterText(
      find.byKey(const ValueKey('waste-type-search')),
      'Barang 7',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('waste-type-7')));
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submission-summary');

    expect(find.text('Barang 2'), findsOneWidget);
    expect(find.text('Barang 7'), findsOneWidget);
    expect(find.text('Barang 1'), findsNothing);
  });

  testWidgets('recalculates multiple rates and switches incentive preference', (
    tester,
  ) async {
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.url.path == WasteApiContract.collectionPointsPath) {
          return http.Response(
            jsonEncode({
              'results': [
                _pointFixture(),
                {..._pointFixture(), 'id': '21', 'name': 'Titik Kedua'},
              ],
            }),
            200,
          );
        }
        return _fixtureHandler(request);
      },
    );
    await tester.pumpAndSettle();

    for (final id in ['1', '2']) {
      await _scrollTo(tester, 'waste-type-$id');
      await tester.tap(find.byKey(ValueKey('waste-type-$id')));
      await tester.pumpAndSettle();
    }

    await _scrollTo(tester, 'weight-1');
    await tester.enterText(find.byKey(const ValueKey('weight-1')), '1,25');
    await tester.enterText(find.byKey(const ValueKey('weight-2')), '2');
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'collection-point-20');
    await tester.tap(find.byKey(const ValueKey('collection-point-20')));
    await tester.tap(find.byKey(const ValueKey('collection-point-21')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<Semantics>(find.byKey(const ValueKey('collection-point-20')))
          .properties
          .selected,
      isFalse,
    );
    expect(
      tester
          .widget<Semantics>(find.byKey(const ValueKey('collection-point-21')))
          .properties
          .selected,
      isTrue,
    );

    await _scrollTo(tester, 'preference-donation');
    await tester.tap(find.byKey(const ValueKey('preference-donation')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('preference-wallet')));
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submission-summary');

    expect(find.text('3.25 kg'), findsOneWidget);
    expect(find.text('Rp 15.000'), findsOneWidget);
    expect(find.text('Titik Kedua'), findsOneWidget);
    expect(find.text('Masuk ke dompet'), findsOneWidget);
    expect(
      find.text(
        'Berat dan insentif di atas merupakan perkiraan. Nilai akhir ditentukan setelah penimbangan petugas.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('does not present a missing incentive rate as zero', (
    tester,
  ) async {
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.url.path == WasteApiContract.wasteTypesPath) {
          return http.Response(
            jsonEncode({
              'results': [
                {'id': '1', 'name': 'Barang tanpa tarif'},
              ],
            }),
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
    await _scrollTo(tester, 'weight-1');
    await tester.enterText(find.byKey(const ValueKey('weight-1')), '2');
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submission-summary');

    expect(find.text('Belum tersedia'), findsOneWidget);
    expect(find.text('Rp 0'), findsNothing);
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
    var submissionRequests = 0;
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.method == 'POST') submissionRequests++;
        return _fixtureHandler(request);
      },
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submit-waste');

    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('submit-waste')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pump();
    expect(submissionRequests, 0);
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
    expect(submittedBody['incentive_allocation'], 'wallet');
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

  testWidgets('recovers from server failure and retries with preserved input', (
    tester,
  ) async {
    var submissionRequests = 0;
    await _pumpSubmissionPage(
      tester,
      handler: (request) async {
        if (request.method == 'POST') {
          submissionRequests++;
          if (submissionRequests == 1) {
            return http.Response('', 503);
          }
          return http.Response(
            jsonEncode(_createdSubmissionFixture(id: 'retry-73')),
            201,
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

    expect(
      find.text('Server sedang bermasalah. Coba lagi nanti.'),
      findsOneWidget,
    );
    expect(find.text('Detail retry-73'), findsNothing);
    expect(find.text('Pengajuan setoran berhasil dikirim.'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('submit-waste')))
          .onPressed,
      isNotNull,
    );

    await _scrollTo(tester, 'weight-1', delta: -300);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('weight-1')))
          .controller
          ?.text,
      '2,5',
    );
    await _scrollTo(tester, 'submit-waste');
    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pumpAndSettle();

    expect(submissionRequests, 2);
    expect(find.text('Detail retry-73'), findsOneWidget);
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
