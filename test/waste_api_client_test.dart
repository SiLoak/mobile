import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_client.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_contract.dart';
import 'package:siloak_mobile/features/waste/domain/collection_point.dart';
import 'package:siloak_mobile/features/waste/domain/incentive_preference.dart';
import 'package:siloak_mobile/features/waste/domain/submission.dart';
import 'package:siloak_mobile/features/waste/domain/submission_draft.dart';
import 'package:siloak_mobile/features/waste/domain/submission_item.dart';
import 'package:siloak_mobile/features/waste/domain/submission_status.dart';

const _fixtureBaseUri = 'https://test.invalid';
// Responses below are test fixtures only, not verified backend contracts.

Map<String, dynamic> _submissionFixture({
  String id = '18',
  String status = 'pending',
}) => {
  'id': id,
  'status': status,
  'incentive_allocation': 'wallet',
  'collection_point': {'id': '4', 'name': 'Titik Uji'},
  'items': [
    {
      'waste_type': {'id': '2', 'name': 'Kardus', 'rate_per_kg': 1200},
      'estimated_weight': 3.5,
      if (status == 'verified') 'actual_weight': 3.1,
    },
  ],
};

SubmissionDraft _draft() => const SubmissionDraft(
  items: [
    SubmissionItem(wasteTypeId: '2', estimatedWeightKg: 3.5),
    SubmissionItem(wasteTypeId: '5', estimatedWeightKg: 1.25),
  ],
  collectionPoint: CollectionPoint(id: '4', name: 'Titik Uji'),
  incentivePreference: IncentivePreference.donation,
);

void main() {
  const store = AuthSessionStore();
  final baseUri = Uri.parse(_fixtureBaseUri);

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      AuthSessionStore.tokenKey: 'fixture-test-token',
    });
  });

  WasteApiClient makeClient(
    Future<http.Response> Function(http.Request) handler, {
    String? collectionPointsPath,
    Duration timeout = const Duration(seconds: 30),
    Uri? requestBaseUri,
  }) {
    return WasteApiClient(
      client: MockClient(handler),
      baseUri: requestBaseUri ?? baseUri,
      store: store,
      collectionPointsPath:
          collectionPointsPath ?? WasteApiContract.collectionPointsPath,
      requestTimeout: timeout,
    );
  }

  http.Response fixtureResponse(Object body, {int status = 200}) =>
      http.Response(jsonEncode(body), status);

  test('gets catalog with documented path and bearer authorization', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return fixtureResponse({
        'count': 1,
        'next': null,
        'previous': null,
        'results': [
          {'id': 2, 'name': 'Kardus', 'rate_per_kg': '1200'},
        ],
      });
    });

    final page = await client.getWasteTypes(page: 1);
    expect(captured?.method, 'GET');
    expect(
      captured?.url.toString(),
      '$_fixtureBaseUri/api/v1/waste/types/?page=1',
    );
    expect(captured?.headers['Authorization'], 'Bearer fixture-test-token');
    expect(captured?.headers['Accept'], 'application/json');
    expect(page.results.single.name, 'Kardus');
    expect(page.results.single.pricePerKg, 1200);
    expect(page.count, 1);
  });

  test('gets waste type detail', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return fixtureResponse({'id': 2, 'name': 'Kardus'});
    });

    final type = await client.getWasteType('2');
    expect(captured?.method, 'GET');
    expect(captured?.url.path, '/api/v1/waste/types/2/');
    expect(type.id, '2');
  });

  test('encodes waste type identifiers and maps unavailable types', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return http.Response('{"detail":"not found"}', 404);
    });

    await expectLater(
      client.getWasteType('missing/type'),
      throwsA(
        isA<WasteApiException>()
            .having((error) => error.statusCode, 'statusCode', 404)
            .having(
              (error) => error.message,
              'message',
              contains('tidak ditemukan'),
            ),
      ),
    );
    expect(captured?.url.path, '/api/v1/waste/types/missing%2Ftype/');
  });

  test(
    'handles empty catalog and detail responses with missing optional fields',
    () async {
      var requests = 0;
      final client = makeClient((request) async {
        requests++;
        return fixtureResponse(
          requests == 1 ? [] : {'id': '7', 'name': 'Kaca'},
        );
      });

      final catalog = await client.getWasteTypes();
      final detail = await client.getWasteType('7');

      expect(catalog.results, isEmpty);
      expect(catalog.count, 0);
      expect(detail.id, '7');
      expect(detail.category, isNull);
      expect(detail.description, isNull);
      expect(detail.pricePerKg, isNull);
    },
  );

  test('normalizes trailing slashes on a configured base URI', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return fixtureResponse([]);
    }, requestBaseUri: Uri.parse('https://test.invalid/api///'));

    await client.getWasteTypes();

    expect(
      captured?.url.toString(),
      'https://test.invalid/api/api/v1/waste/types/',
    );
  });

  test('unwraps data envelopes around paginated results', () async {
    final client = makeClient(
      (request) async => fixtureResponse({
        'data': {
          'count': 1,
          'results': [
            {'id': '6', 'name': 'Logam'},
          ],
        },
      }),
    );

    final page = await client.getWasteTypes();
    expect(page.count, 1);
    expect(page.results.single.name, 'Logam');
  });

  test('retrieves paginated submission list and maps records', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return fixtureResponse({
        'count': 8,
        'next': 'https://test.invalid/api/v1/waste/submissions/?page=2',
        'previous': null,
        'results': [_submissionFixture()],
      });
    });

    final page = await client.getSubmissions();
    expect(captured?.url.path, '/api/v1/waste/submissions/');
    expect(page.results.single, isA<Submission>());
    expect(page.results.single.id, '18');
    expect(page.count, 8);
    expect(page.next, contains('page=2'));
  });

  test('page-number requests stay on the configured origin', () async {
    final requests = <http.Request>[];
    final client = makeClient((request) async {
      requests.add(request);
      return fixtureResponse({
        'count': 2,
        'next': 'https://untrusted.invalid/api/v1/waste/submissions/?page=3',
        'results': [],
      });
    });

    final firstPage = await client.getSubmissions(page: 2);
    await client.getSubmissionHistory(page: 3);

    expect(
      firstPage.next,
      'https://untrusted.invalid/api/v1/waste/submissions/?page=3',
    );
    expect(requests, hasLength(2));
    expect(requests.first.url.origin, baseUri.origin);
    expect(requests.first.url.queryParameters['page'], '2');
    expect(requests.last.url.origin, baseUri.origin);
    expect(requests.last.url.path, '/api/v1/waste/submissions/history/');
    expect(requests.last.url.queryParameters['page'], '3');
    expect(
      requests.every(
        (request) =>
            request.headers['Authorization'] == 'Bearer fixture-test-token',
      ),
      isTrue,
    );
  });

  test(
    'uses the result count and detects final page when pagination is absent',
    () async {
      final client = makeClient(
        (request) async => fixtureResponse([
          {'id': '1', 'name': 'Kertas'},
          {'id': '2', 'name': 'Logam'},
        ]),
      );

      final page = await client.getWasteTypes();

      expect(page.results, hasLength(2));
      expect(page.count, 2);
      expect(page.next, isNull);
      expect(page.previous, isNull);
    },
  );

  test('gets submission detail', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return fixtureResponse(_submissionFixture(id: 'id with space'));
    });

    final submission = await client.getSubmission('id with space');
    expect(captured?.method, 'GET');
    expect(captured?.url.path, '/api/v1/waste/submissions/id%20with%20space/');
    expect(submission.id, 'id with space');
  });

  test(
    'maps known and unsupported submission statuses and optional totals',
    () async {
      for (final entry in <String, SubmissionStatus>{
        'pending': SubmissionStatus.pending,
        'verified': SubmissionStatus.verified,
        'canceled': SubmissionStatus.canceled,
        'in_review': SubmissionStatus.unknown,
      }.entries) {
        final client = makeClient(
          (request) async => fixtureResponse({
            'id': '18',
            'status': entry.key,
            'items': [
              {
                'waste_type': {'id': '2', 'name': 'Kardus'},
                'estimated_weight': 3.5,
              },
            ],
          }),
        );

        final submission = await client.getSubmission('18');

        expect(submission.status, entry.value);
        expect(submission.estimatedIncentiveAmount, isNull);
        expect(submission.finalIncentiveAmount, isNull);
        expect(submission.items.single.actualWeightKg, isNull);
      }
    },
  );

  test('posts draft payload and maps created submission', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return fixtureResponse(_submissionFixture(), status: 201);
    });

    final result = await client.createSubmission(_draft());
    expect(captured?.method, 'POST');
    expect(captured?.url.path, '/api/v1/waste/submissions/');
    expect(captured?.headers['Authorization'], 'Bearer fixture-test-token');
    expect(captured?.headers['Content-Type'], 'application/json');
    expect(jsonDecode(captured!.body), {
      'items': [
        {'waste_type': '2', 'estimated_weight': 3.5},
        {'waste_type': '5', 'estimated_weight': 1.25},
      ],
      'collection_point': '4',
      'incentive_allocation': 'donation',
    });
    expect(result?.id, '18');
  });

  test('posts wallet preference using the API value', () async {
    http.Request? captured;
    final walletDraft = SubmissionDraft(
      items: _draft().items,
      collectionPoint: _draft().collectionPoint,
      incentivePreference: IncentivePreference.wallet,
    );
    final client = makeClient((request) async {
      captured = request;
      return fixtureResponse(_submissionFixture(), status: 201);
    });

    await client.createSubmission(walletDraft);

    expect(
      (jsonDecode(captured!.body)
          as Map<String, dynamic>)['incentive_allocation'],
      'wallet',
    );
  });

  test('returns null when create succeeds without a response body', () async {
    final client = makeClient((request) async => http.Response('', 204));

    expect(await client.createSubmission(_draft()), isNull);
  });

  test('rejects malformed successful create response data', () async {
    final client = makeClient(
      (request) async => http.Response('<html>not JSON</html>', 201),
    );

    await expectLater(
      client.createSubmission(_draft()),
      throwsA(
        isA<WasteApiException>().having(
          (error) => error.message,
          'message',
          contains('Format respons server tidak valid'),
        ),
      ),
    );
  });

  test('patches pending submission with draft payload', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return fixtureResponse(_submissionFixture());
    });

    await client.updateSubmission('18', _draft());
    expect(captured?.method, 'PATCH');
    expect(captured?.url.path, '/api/v1/waste/submissions/18/');
    expect(captured?.headers['Content-Type'], 'application/json');
    expect(jsonDecode(captured!.body), _draft().toJson());
  });

  test('maps update validation and conflict responses', () async {
    for (final entry in <int, String>{
      400: 'Berat tidak valid.',
      409: 'status terbaru',
    }.entries) {
      final client = makeClient(
        (request) async =>
            http.Response(jsonEncode({'detail': entry.value}), entry.key),
      );

      await expectLater(
        client.updateSubmission('18', _draft()),
        throwsA(
          isA<WasteApiException>()
              .having((error) => error.statusCode, 'statusCode', entry.key)
              .having(
                (error) => error.message,
                'message',
                contains(entry.value),
              ),
        ),
      );
    }
  });

  test('deletes a submission and accepts no-content response', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return http.Response('', 204);
    });

    await client.cancelSubmission('18');
    expect(captured?.method, 'DELETE');
    expect(captured?.url.path, '/api/v1/waste/submissions/18/');
    expect(captured?.headers['Authorization'], 'Bearer fixture-test-token');
  });

  test('accepts supported cancellation success statuses', () async {
    for (final status in [200, 202, 204]) {
      final client = makeClient((request) async => http.Response('', status));

      await expectLater(client.cancelSubmission('18'), completes);
    }
  });

  test(
    'maps cancellation conflicts without treating them as success',
    () async {
      final client = makeClient(
        (request) async =>
            http.Response('{"detail":"Status pengajuan sudah berubah."}', 409),
      );

      await expectLater(
        client.cancelSubmission('18'),
        throwsA(
          isA<WasteApiException>()
              .having((error) => error.statusCode, 'statusCode', 409)
              .having(
                (error) => error.message,
                'message',
                contains('Status pengajuan sudah berubah.'),
              ),
        ),
      );
    },
  );

  test('retrieves history from the explicit history route', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return fixtureResponse({
        'submissions': [_submissionFixture(status: 'verified')],
      });
    });

    final page = await client.getSubmissionHistory();
    expect(captured?.url.path, '/api/v1/waste/submissions/history/');
    expect(page.results.single.status, SubmissionStatus.verified);
  });

  test('returns empty submission and history pages', () async {
    final requests = <http.Request>[];
    final client = makeClient((request) async {
      requests.add(request);
      return fixtureResponse([]);
    });

    final submissions = await client.getSubmissions();
    final history = await client.getSubmissionHistory();

    expect(submissions.results, isEmpty);
    expect(submissions.count, 0);
    expect(history.results, isEmpty);
    expect(history.count, 0);
    expect(requests.first.url.path, '/api/v1/waste/submissions/');
    expect(requests.last.url.path, '/api/v1/waste/submissions/history/');
  });

  test('uses the configurable location adapter path', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return fixtureResponse({
        'points': [
          {
            'id': 4,
            'name': 'Titik Uji',
            'address': 'Alamat Uji',
            'latitude': -6.2,
            'longitude': 106.8,
          },
        ],
      });
    }, collectionPointsPath: '/test-fixture/collection-points/');

    final points = await client.getCollectionPoints();
    expect(captured?.url.path, '/test-fixture/collection-points/');
    expect(points.results.single, isA<CollectionPoint>());
    expect(points.results.single.latitude, -6.2);
  });

  test('parses collection points from the default adapter path', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return fixtureResponse({
        'results': [
          {
            'id': 4,
            'name': 'Titik Uji',
            'address': 'Alamat Uji',
            'operating_hours': '08.00-16.00',
          },
        ],
      });
    });

    final page = await client.getCollectionPoints();
    expect(captured?.url.path, '/location/api/points/');
    expect(page.results.single.name, 'Titik Uji');
  });

  test(
    'handles empty, optional, and malformed collection point responses',
    () async {
      var requests = 0;
      final client = makeClient((request) async {
        requests++;
        if (requests == 1) return fixtureResponse({'points': []});
        if (requests == 2) {
          return fixtureResponse({
            'results': [
              {'id': '9', 'name': 'Titik Minimal'},
            ],
          });
        }
        return fixtureResponse({
          'points': {'unexpected': 'object'},
        });
      });

      final empty = await client.getCollectionPoints();
      final minimal = await client.getCollectionPoints();
      expect(empty.results, isEmpty);
      expect(minimal.results.single.id, '9');
      expect(minimal.results.single.address, isNull);
      expect(minimal.results.single.latitude, isNull);
      expect(minimal.results.single.longitude, isNull);
      expect(minimal.results.single.operatingHours, isNull);

      await expectLater(
        client.getCollectionPoints(),
        throwsA(
          isA<WasteApiException>().having(
            (error) => error.message,
            'message',
            contains('Format daftar dari server tidak sesuai'),
          ),
        ),
      );
    },
  );

  test('uses shared authentication and network error handling for collection points', () async {
    final unauthorizedClient = makeClient(
      (request) async => http.Response('', 401),
    );
    await expectLater(
      unauthorizedClient.getCollectionPoints(),
      throwsA(
        isA<WasteApiException>().having(
          (error) => error.statusCode,
          'statusCode',
          401,
        ),
      ),
    );

    final offlineClient = makeClient((request) async {
      throw http.ClientException('fixture network failure');
    });
    await expectLater(
      offlineClient.getCollectionPoints(),
      throwsA(
        isA<WasteApiException>().having(
          (error) => error.message,
          'message',
          contains('Periksa koneksi internet'),
        ),
      ),
    );
  });

  test('maps unauthorized cancellation response', () async {
    final client = makeClient((request) async => http.Response('', 401));

    await expectLater(
      client.cancelSubmission('18'),
      throwsA(
        isA<WasteApiException>()
            .having((error) => error.statusCode, 'statusCode', 401)
            .having(
              (error) => error.message,
              'message',
              contains('Silakan masuk kembali'),
            ),
      ),
    );
  });

  test(
    'returns a clear error without making a request when token is missing',
    () async {
      await store.clearToken();
      var requestSent = false;
      final client = makeClient((request) async {
        requestSent = true;
        return http.Response('', 200);
      });

      await expectLater(
        client.getWasteTypes(),
        throwsA(
          isA<WasteApiException>().having(
            (error) => error.message,
            'message',
            contains('Sesi masuk tidak ditemukan'),
          ),
        ),
      );
      expect(requestSent, isFalse);
    },
  );

  test(
    'does not send requests with an empty or whitespace-only token',
    () async {
      var requestSent = false;
      final client = makeClient((request) async {
        requestSent = true;
        return fixtureResponse([]);
      });

      for (final token in ['', '   ']) {
        await store.setToken(token);
        await expectLater(
          client.getWasteTypes(),
          throwsA(
            isA<WasteApiException>().having(
              (error) => error.message,
              'message',
              contains('Sesi masuk tidak ditemukan'),
            ),
          ),
        );
      }
      expect(requestSent, isFalse);
    },
  );

  test(
    'maps backend validation response to a Bahasa Indonesia message',
    () async {
      final client = makeClient(
        (request) async => http.Response(
          jsonEncode({
            'errors': {
              'items': ['Berat tidak valid.'],
            },
          }),
          400,
        ),
      );

      await expectLater(
        client.createSubmission(_draft()),
        throwsA(
          isA<WasteApiException>()
              .having((error) => error.statusCode, 'statusCode', 400)
              .having(
                (error) => error.message,
                'message',
                'Berat tidak valid.',
              ),
        ),
      );
    },
  );

  test('maps unauthorized response to session-expired message', () async {
    final client = makeClient(
      (request) async => http.Response('{"detail":"expired"}', 401),
    );

    await expectLater(
      client.getSubmissions(),
      throwsA(
        isA<WasteApiException>()
            .having((error) => error.statusCode, 'statusCode', 401)
            .having(
              (error) => error.message,
              'message',
              contains('Silakan masuk kembali'),
            ),
      ),
    );
  });

  test(
    'maps forbidden, missing resource, conflict, and server errors',
    () async {
      for (final entry in <int, String>{
        403: 'tidak memiliki izin',
        404: 'tidak ditemukan',
        409: 'status terbaru',
        500: 'Server sedang bermasalah',
      }.entries) {
        final client = makeClient(
          (request) async => http.Response('{}', entry.key),
        );
        await expectLater(
          client.getSubmissions(),
          throwsA(
            isA<WasteApiException>()
                .having((error) => error.statusCode, 'statusCode', entry.key)
                .having(
                  (error) => error.message,
                  'message',
                  contains(entry.value),
                ),
          ),
        );
      }
    },
  );

  test('maps method, validation, throttling, and gateway errors', () async {
    for (final entry in <int, String>{
      405: 'Gagal memuat jenis sampah.',
      422: 'Gagal memuat jenis sampah.',
      429: 'Gagal memuat jenis sampah.',
      502: 'Server sedang bermasalah.',
      503: 'Server sedang bermasalah.',
    }.entries) {
      final client = makeClient(
        (request) async => http.Response('<html>unavailable</html>', entry.key),
      );

      await expectLater(
        client.getWasteTypes(),
        throwsA(
          isA<WasteApiException>()
              .having((error) => error.statusCode, 'statusCode', entry.key)
              .having(
                (error) => error.message,
                'message',
                contains(entry.value),
              ),
        ),
      );
    }
  });

  test(
    'redacts the authentication token if the server echoes it in an error',
    () async {
      const token = 'fixture-test-token';
      final client = makeClient(
        (request) async => http.Response(
          jsonEncode({'detail': 'Rejected authorization $token'}),
          400,
        ),
      );

      await expectLater(
        client.createSubmission(_draft()),
        throwsA(
          isA<WasteApiException>()
              .having(
                (error) => error.message,
                'message',
                isNot(contains(token)),
              )
              .having(
                (error) => error.toString(),
                'toString',
                isNot(contains(token)),
              ),
        ),
      );
    },
  );

  test('rejects malformed JSON and empty successful data response', () async {
    final malformedClient = makeClient(
      (request) async => http.Response('{invalid', 200),
    );
    await expectLater(
      malformedClient.getWasteTypes(),
      throwsA(
        isA<WasteApiException>().having(
          (error) => error.message,
          'message',
          contains('Format respons server tidak valid'),
        ),
      ),
    );

    final emptyClient = makeClient((request) async => http.Response('', 200));
    await expectLater(
      emptyClient.getSubmission('18'),
      throwsA(
        isA<WasteApiException>().having(
          (error) => error.message,
          'message',
          contains('respons kosong'),
        ),
      ),
    );
  });

  test('reports network errors with a retry-friendly message', () async {
    final client = makeClient((request) async {
      throw http.ClientException('fixture network failure');
    });

    await expectLater(
      client.getWasteTypes(),
      throwsA(
        isA<WasteApiException>().having(
          (error) => error.message,
          'message',
          contains('Periksa koneksi internet'),
        ),
      ),
    );
  });

  test('reports request timeout', () async {
    final client = makeClient((request) async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return http.Response('[]', 200);
    }, timeout: const Duration(milliseconds: 1));

    await expectLater(
      client.getWasteTypes(),
      throwsA(
        isA<WasteApiException>().having(
          (error) => error.message,
          'message',
          contains('melewati batas waktu'),
        ),
      ),
    );
  });

  test(
    'maps malformed page structures and unexpected HTML responses',
    () async {
      final malformedPage = makeClient(
        (request) async => fixtureResponse({
          'results': {'unexpected': 'object'},
        }),
      );
      await expectLater(
        malformedPage.getWasteTypes(),
        throwsA(
          isA<WasteApiException>().having(
            (error) => error.message,
            'message',
            contains('Format daftar dari server tidak sesuai'),
          ),
        ),
      );

      final htmlResponse = makeClient(
        (request) async => http.Response('<html>sign in</html>', 200),
      );
      await expectLater(
        htmlResponse.getSubmission('18'),
        throwsA(
          isA<WasteApiException>().having(
            (error) => error.message,
            'message',
            contains('Format respons server tidak valid'),
          ),
        ),
      );
    },
  );
}
