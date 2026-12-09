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
import 'package:siloak_mobile/features/waste/presentation/edit_submission_page.dart';

// These JSON responses are test fixtures only; they are not live API data.
Map<String, dynamic> _submissionFixture({
  String status = 'pending',
  double weight = 2.5,
}) => {
  'id': '31',
  'status': status,
  'incentive_allocation': 'wallet',
  'collection_point': {'id': '20', 'name': 'Titik Uji'},
  'items': [
    {
      'waste_type': {'id': '1', 'name': 'Kertas', 'rate_per_kg': 2500},
      'estimated_weight': weight,
    },
  ],
};

Map<String, dynamic> _pointFixture() => {
  'id': '20',
  'name': 'Titik Uji',
  'address': 'Jl. Contoh',
  'operating_hours': '08:00-16:00',
};

Future<void> _pumpEditPage(
  WidgetTester tester, {
  required Future<http.Response> Function(http.Request) handler,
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
    initialLocation: '/waste/31',
    routes: [
      GoRoute(
        path: '/waste/:submissionId',
        builder: (context, state) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => context.push('/waste/31/edit'),
              child: const Text('Buka edit'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/waste/:submissionId/edit',
        builder: (context, state) => Scaffold(
          appBar: AppBar(leading: const BackButton()),
          body: EditSubmissionPage(
            submissionId: state.pathParameters['submissionId'] ?? '',
            apiClient: client,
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
  await tester.tap(find.text('Buka edit'));
  await tester.pumpAndSettle();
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

Future<http.Response> _fixtureResponse(http.Request request) async {
  if (request.url.path == '${WasteApiContract.submissionsPath}31/') {
    return http.Response(jsonEncode(_submissionFixture()), 200);
  }
  if (request.url.path == WasteApiContract.wasteTypesPath) {
    return http.Response(
      jsonEncode({
        'results': [
          {
            'id': '1',
            'name': 'Kertas',
            'category': 'Daur ulang',
            'rate_per_kg': 2500,
          },
        ],
      }),
      200,
    );
  }
  if (request.url.path == WasteApiContract.collectionPointsPath) {
    return http.Response(
      jsonEncode({
        'results': [_pointFixture()],
      }),
      200,
    );
  }
  if (request.method == 'PATCH') {
    final payload = jsonDecode(request.body) as Map<String, dynamic>;
    final items = payload['items'] as List<dynamic>;
    return http.Response(
      jsonEncode(
        _submissionFixture(weight: items.first['estimated_weight'] as double),
      ),
      200,
    );
  }
  return http.Response('{}', 404);
}

void main() {
  testWidgets('does not expose the form for an unknown submission status', (
    tester,
  ) async {
    var catalogRequests = 0;
    await _pumpEditPage(
      tester,
      handler: (request) async {
        if (request.url.path == '/api/v1/waste/submissions/31/') {
          return http.Response(
            jsonEncode(_submissionFixture(status: 'processing_review')),
            200,
          );
        }
        catalogRequests++;
        return _fixtureResponse(request);
      },
    );

    expect(
      find.text('Status pengajuan tidak dikenali. Pengubahan dinonaktifkan.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('submit-waste')), findsNothing);
    expect(catalogRequests, 0);
  });

  testWidgets('retries a failed edit-page load without showing an editor', (
    tester,
  ) async {
    var submissionReads = 0;
    await _pumpEditPage(
      tester,
      handler: (request) async {
        if (request.url.path == '/api/v1/waste/submissions/31/') {
          submissionReads++;
          if (submissionReads == 1) return http.Response('', 503);
        }
        return _fixtureResponse(request);
      },
    );

    expect(find.text('Pengajuan gagal dimuat'), findsOneWidget);
    expect(find.byKey(const ValueKey('submit-waste')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('retry-edit-submission')));
    await tester.pumpAndSettle();

    expect(submissionReads, 2);
    expect(find.text('Ubah Setoran #31'), findsOneWidget);
    await _scrollTo(tester, 'submit-waste');
    expect(find.byKey(const ValueKey('submit-waste')), findsOneWidget);
  });

  testWidgets('prefills the pending submission and updates it with PATCH', (
    tester,
  ) async {
    http.Request? patchRequest;
    await _pumpEditPage(
      tester,
      handler: (request) async {
        if (request.method == 'PATCH') patchRequest = request;
        return _fixtureResponse(request);
      },
    );

    expect(find.text('Ubah Setoran #31'), findsOneWidget);
    await _scrollTo(tester, 'weight-1');
    final weightField = find.byKey(const ValueKey('weight-1'));
    expect(tester.widget<TextField>(weightField).controller?.text, '2.5');
    await tester.enterText(weightField, '4,25');
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submit-waste');
    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pumpAndSettle();

    expect(patchRequest?.method, 'PATCH');
    expect(patchRequest?.url.path, '/api/v1/waste/submissions/31/');
    expect(jsonDecode(patchRequest!.body), {
      'items': [
        {'waste_type': '1', 'estimated_weight': 4.25},
      ],
      'collection_point': '20',
      'incentive_allocation': 'wallet',
    });
    expect(find.text('Buka edit'), findsOneWidget);
  });

  testWidgets('does not make a request when saving an unchanged draft', (
    tester,
  ) async {
    var patchRequests = 0;
    var submissionReads = 0;
    await _pumpEditPage(
      tester,
      handler: (request) async {
        if (request.url.path == '/api/v1/waste/submissions/31/') {
          submissionReads++;
        }
        if (request.method == 'PATCH') patchRequests++;
        return _fixtureResponse(request);
      },
    );

    await _scrollTo(tester, 'submit-waste');
    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pumpAndSettle();

    expect(submissionReads, 1);
    expect(patchRequests, 0);
    expect(find.text('Buka edit'), findsOneWidget);
  });

  testWidgets('prevents duplicate updates while PATCH is in progress', (
    tester,
  ) async {
    final patchResponse = Completer<http.Response>();
    var patchRequests = 0;
    await _pumpEditPage(
      tester,
      handler: (request) {
        if (request.method == 'PATCH') {
          patchRequests++;
          return patchResponse.future;
        }
        return _fixtureResponse(request);
      },
    );

    await _scrollTo(tester, 'weight-1');
    await tester.enterText(find.byKey(const ValueKey('weight-1')), '4');
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submit-waste');
    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(patchRequests, 1);
    final submitButton = tester.widget<FilledButton>(
      find.byKey(const ValueKey('submit-waste')),
    );
    expect(submitButton.onPressed, isNull);
    expect(find.text('Menyimpan...'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pump();
    expect(patchRequests, 1);

    patchResponse.complete(
      http.Response(jsonEncode(_submissionFixture(weight: 4)), 200),
    );
    await tester.pumpAndSettle();
    expect(find.text('Buka edit'), findsOneWidget);
    expect(patchRequests, 1);
  });

  testWidgets('preserves edited values and blocks save on server conflict', (
    tester,
  ) async {
    var submissionReads = 0;
    var patchRequests = 0;
    await _pumpEditPage(
      tester,
      handler: (request) async {
        if (request.url.path == '/api/v1/waste/submissions/31/') {
          submissionReads++;
          return http.Response(
            jsonEncode(
              _submissionFixture(weight: submissionReads == 1 ? 2.5 : 3),
            ),
            200,
          );
        }
        if (request.method == 'PATCH') patchRequests++;
        return _fixtureResponse(request);
      },
    );

    final weightField = find.byKey(const ValueKey('weight-1'));
    await _scrollTo(tester, 'weight-1');
    await tester.enterText(weightField, '6');
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submit-waste');
    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pumpAndSettle();

    expect(submissionReads, 2);
    expect(patchRequests, 0);
    expect(find.textContaining('Pengajuan berubah di server'), findsOneWidget);
    expect(find.byKey(const ValueKey('submit-waste')), findsNothing);
    await _scrollUpTo(tester, 'weight-1');
    expect(tester.widget<TextField>(weightField).controller?.text, '6');
  });

  testWidgets('does not PATCH when status changed before save', (tester) async {
    var submissionReads = 0;
    var patchRequests = 0;
    await _pumpEditPage(
      tester,
      handler: (request) async {
        if (request.url.path == '/api/v1/waste/submissions/31/') {
          submissionReads++;
          return http.Response(
            jsonEncode(
              _submissionFixture(
                status: submissionReads == 1 ? 'pending' : 'verified',
                weight: 2.5,
              ),
            ),
            200,
          );
        }
        if (request.method == 'PATCH') patchRequests++;
        return _fixtureResponse(request);
      },
    );

    await _scrollTo(tester, 'weight-1');
    await tester.enterText(find.byKey(const ValueKey('weight-1')), '3');
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submit-waste');
    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pumpAndSettle();

    expect(submissionReads, 2);
    expect(patchRequests, 0);
    expect(find.text('Terverifikasi'), findsOneWidget);
    expect(find.byKey(const ValueKey('submit-waste')), findsNothing);
  });

  testWidgets('preserves edited values after a backend validation failure', (
    tester,
  ) async {
    await _pumpEditPage(
      tester,
      handler: (request) async {
        if (request.method == 'PATCH') {
          return http.Response(
            jsonEncode({'detail': 'Berat melebihi batas.'}),
            400,
          );
        }
        return _fixtureResponse(request);
      },
    );

    await _scrollTo(tester, 'weight-1');
    final weightField = find.byKey(const ValueKey('weight-1'));
    await tester.enterText(weightField, '6');
    await tester.pumpAndSettle();
    await _scrollTo(tester, 'submit-waste');
    await tester.tap(find.byKey(const ValueKey('submit-waste')));
    await tester.pumpAndSettle();

    expect(find.text('Berat melebihi batas.'), findsOneWidget);
    await _scrollUpTo(tester, 'weight-1');
    expect(tester.widget<TextField>(weightField).controller?.text, '6');
  });

  testWidgets('asks before discarding edited values', (tester) async {
    await _pumpEditPage(tester, handler: _fixtureResponse);
    await _scrollTo(tester, 'preference-donation');
    await tester.tap(find.byKey(const ValueKey('preference-donation')));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Buang perubahan?'), findsOneWidget);
    await tester.tap(find.text('Lanjut Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Buang perubahan?'), findsNothing);
    expect(find.text('Donasikan insentif'), findsWidgets);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buang Perubahan'));
    await tester.pumpAndSettle();
    expect(find.text('Buka edit'), findsOneWidget);
  });
}
