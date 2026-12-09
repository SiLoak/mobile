import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/wallet/data/wallet_api_client.dart';

const _baseUri = 'https://test.invalid';

Map<String, dynamic> _summaryFixture() => {
  'balance': '50000.00',
  'total_earned': '75000.00',
  'total_withdrawn': '10000.00',
  'total_donated': '5000.00',
  'default_incentive': 'wallet',
  'transactions': [
    {
      'id': 1,
      'type': 'earning',
      'status': 'success',
      'amount': '25000.00',
      'description': 'Insentif setoran',
      'reference': 'waste_submission:1',
      'destination': '',
      'created_at': '2026-12-09T10:00:00Z',
    },
  ],
  'last_withdrawal': null,
};

void main() {
  const store = AuthSessionStore();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      AuthSessionStore.tokenKey: 'fixture-test-token',
    });
  });

  WalletApiClient makeClient(
    Future<http.Response> Function(http.Request) handler, {
    Duration timeout = const Duration(seconds: 5),
  }) {
    return WalletApiClient(
      client: MockClient(handler),
      baseUri: Uri.parse(_baseUri),
      store: store,
      requestTimeout: timeout,
    );
  }

  test('fetchSummary sends Bearer token to the wallet endpoint', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return http.Response(jsonEncode(_summaryFixture()), 200);
    });

    final summary = await client.fetchSummary();

    expect(captured?.method, 'GET');
    expect(captured?.url.toString(), '$_baseUri/api/v1/wallet/');
    expect(
      captured?.headers['Authorization'],
      'Bearer fixture-test-token',
    );
    expect(summary.balance, 50000);
    expect(summary.totalEarned, 75000);
    expect(summary.defaultIncentive, 'wallet');
    expect(summary.transactions.single.type, 'earning');
    expect(summary.lastWithdrawal, isNull);
  });

  test('updateIncentivePreference PATCHes the wallet endpoint', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({..._summaryFixture(), 'default_incentive': 'donation'}),
        200,
      );
    });

    final preference = await client.updateIncentivePreference('donation');

    expect(captured?.method, 'PATCH');
    expect(captured?.url.toString(), '$_baseUri/api/v1/wallet/');
    expect(jsonDecode(captured!.body), {
      'default_incentive': 'donation',
    });
    expect(preference, 'donation');
  });

  test('submitDonation posts to the donations endpoint', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({'id': 3, 'amount': '5000.00', 'message': 'Semoga bermanfaat.'}),
        201,
      );
    });

    await client.submitDonation(amount: 5000, message: ' Semoga bermanfaat. ');

    expect(captured?.method, 'POST');
    expect(captured?.url.toString(), '$_baseUri/api/v1/wallet/donations/');
    expect(jsonDecode(captured!.body), {
      'amount': 5000,
      'message': 'Semoga bermanfaat.',
    });
  });

  test('submitWithdrawal posts to the withdrawals endpoint', () async {
    http.Request? captured;
    final client = makeClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'id': 1,
          'amount': '10000.00',
          'total_deduction': '10200.00',
          'destination_type': 'bank',
          'destination_name': 'BNI',
          'status': 'processing',
        }),
        201,
      );
    });

    await client.submitWithdrawal(
      destinationType: 'bank',
      destinationName: 'BNI',
      accountNumber: '1234567890',
      accountHolder: 'Test User',
      amount: 10000,
    );

    expect(captured?.method, 'POST');
    expect(captured?.url.toString(), '$_baseUri/api/v1/wallet/withdrawals/');
    expect(jsonDecode(captured!.body), {
      'destination_type': 'bank',
      'destination_name': 'BNI',
      'account_number': '1234567890',
      'account_holder': 'Test User',
      'amount': 10000,
    });
  });

  test('maps DRF validation errors to a readable message', () async {
    final client = makeClient(
      (request) async => http.Response(
        jsonEncode({
          'amount': ['Nominal melebihi saldo tersedia.'],
        }),
        400,
      ),
    );

    await expectLater(
      client.submitWithdrawal(
        destinationType: 'bank',
        destinationName: 'BNI',
        accountNumber: '1234567890',
        accountHolder: 'Test User',
        amount: 10000,
      ),
      throwsA(
        isA<WalletApiException>()
            .having((e) => e.message, 'message', 'Nominal melebihi saldo tersedia.')
            .having((e) => e.statusCode, 'statusCode', 400),
      ),
    );
  });

  test('maps DRF detail errors to a readable message', () async {
    final client = makeClient(
      (request) async => http.Response(
        jsonEncode({
          'detail': 'Saldo tidak cukup untuk nominal penarikan beserta '
              'biaya transfer dan biaya layanan.',
        }),
        400,
      ),
    );

    await expectLater(
      client.submitDonation(amount: 1000),
      throwsA(
        isA<WalletApiException>().having(
          (error) => error.message,
          'message',
          contains('Saldo tidak cukup'),
        ),
      ),
    );
  });

  test('maps unauthorized responses to a session message', () async {
    final client = makeClient(
      (request) async => http.Response('{"detail": "Authentication required."}', 401),
    );

    await expectLater(
      client.fetchSummary(),
      throwsA(
        isA<WalletApiException>()
            .having((e) => e.message, 'message', contains('Sesi login'))
            .having((e) => e.statusCode, 'statusCode', 401),
      ),
    );
  });

  test('maps connection failures to a retry-friendly message', () async {
    final client = makeClient(
      (request) async => throw const SocketException('offline'),
    );

    await expectLater(
      client.fetchSummary(),
      throwsA(
        isA<WalletApiException>().having(
          (error) => error.message,
          'message',
          contains('Tidak dapat terhubung'),
        ),
      ),
    );
  });

  test('maps timeouts to a retry-friendly message', () async {
    final client = makeClient((request) async {
      await Future<void>.delayed(const Duration(seconds: 1));
      return http.Response('{}', 200);
    }, timeout: const Duration(milliseconds: 20));

    await expectLater(
      client.fetchSummary(),
      throwsA(
        isA<WalletApiException>().having(
          (error) => error.message,
          'message',
          contains('batas waktu'),
        ),
      ),
    );
  });

  test('rejects malformed json and html responses', () async {
    final htmlClient = makeClient(
      (request) async => http.Response('<html><body>login</body></html>', 200),
    );
    await expectLater(
      htmlClient.fetchSummary(),
      throwsA(isA<WalletApiException>().having(
        (error) => error.message,
        'message',
        contains('Sesi login'),
      )),
    );

    final junkClient = makeClient(
      (request) async => http.Response('not-json', 200),
    );
    await expectLater(
      junkClient.fetchSummary(),
      throwsA(isA<WalletApiException>().having(
        (error) => error.message,
        'message',
        contains('Gagal memuat data dompet.'),
      )),
    );
  });
}
