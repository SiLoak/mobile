import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siloak_mobile/core/models/user_role.dart';
import 'package:siloak_mobile/features/auth/data/auth_api_client.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';

Map<String, dynamic> _userPayload({
  int id = 1,
  String email = 'user@example.com',
  String firstName = 'Budi',
  String lastName = 'Santoso',
  String phoneNumber = '+628123456789',
  bool needsPhone = false,
  String role = 'giver',
  String? pictureUrl = 'https://example.com/avatar.png',
}) {
  return {
    'id': id,
    'email': email,
    'first_name': firstName,
    'last_name': lastName,
    'phone_number': phoneNumber,
    'needs_phone': needsPhone,
    'role': role,
    'picture_url': pictureUrl,
  };
}

void main() {
  final baseUri = Uri.parse('http://10.0.2.2:8000');
  const store = AuthSessionStore();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AuthApiClient.loginWithIdToken', () {
    test('posts id_token, stores token, and maps giver user', () async {
      http.Request? captured;
      final mockClient = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'token': 'a' * 64,
            'user': _userPayload(role: 'giver', needsPhone: true),
          }),
          200,
        );
      });

      final client = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );

      final user = await client.loginWithIdToken('google-id-token');

      expect(captured?.method, 'POST');
      expect(captured?.url.toString(), 'http://10.0.2.2:8000/auth/api/token/');
      expect(jsonDecode(captured!.body), {'id_token': 'google-id-token'});
      expect(await store.getToken(), 'a' * 64);
      expect(user.id, 1);
      expect(user.email, 'user@example.com');
      expect(user.firstName, 'Budi');
      expect(user.lastName, 'Santoso');
      expect(user.phoneNumber, '+628123456789');
      expect(user.needsPhone, isTrue);
      expect(user.role, UserRole.giver);
      expect(user.pictureUrl, 'https://example.com/avatar.png');
    });

    test('maps collector role variant', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'token': 'b' * 64,
            'user': _userPayload(
              id: 2,
              role: 'collector',
              pictureUrl: null,
            ),
          }),
          200,
        );
      });

      final client = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );

      final user = await client.loginWithIdToken('collector-token');

      expect(user.id, 2);
      expect(user.role, UserRole.collector);
      expect(user.pictureUrl, isNull);
      expect(await store.getToken(), 'b' * 64);
    });

    test('throws with detail message on 400', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'detail': 'Token Google tidak valid.'}),
          400,
        );
      });

      final client = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );

      await expectLater(
        () => client.loginWithIdToken('bad-token'),
        throwsA(
          isA<AuthApiException>()
              .having((e) => e.message, 'message', 'Token Google tidak valid.')
              .having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
      expect(await store.getToken(), isNull);
    });
  });

  group('AuthApiClient.me', () {
    test('sends Authorization Bearer header and maps 200 response', () async {
      await store.setToken('stored-token');
      http.Request? captured;
      final mockClient = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_userPayload(role: 'collector')), 200);
      });

      final client = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );

      final user = await client.me();

      expect(captured?.method, 'GET');
      expect(captured?.url.toString(), 'http://10.0.2.2:8000/auth/api/me/');
      expect(captured?.headers['Authorization'], 'Bearer stored-token');
      expect(user, isNotNull);
      expect(user!.role, UserRole.collector);
    });

    test('returns null and clears store on 401', () async {
      await store.setToken('expired-token');
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'detail': 'Invalid token.'}), 401);
      });

      final client = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );

      final user = await client.me();

      expect(user, isNull);
      expect(await store.getToken(), isNull);
    });
  });

  group('AuthApiClient.submitPhone', () {
    test('posts phone_number with Bearer token and returns updated user', () async {
      await store.setToken('active-token');
      http.Request? captured;
      final mockClient = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode(
            _userPayload(phoneNumber: '+628111222333', needsPhone: false),
          ),
          200,
        );
      });

      final client = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );

      final user = await client.submitPhone('+628111222333');

      expect(captured?.method, 'POST');
      expect(captured?.url.toString(), 'http://10.0.2.2:8000/auth/api/phone/');
      expect(captured?.headers['Authorization'], 'Bearer active-token');
      expect(jsonDecode(captured!.body), {'phone_number': '+628111222333'});
      expect(user.phoneNumber, '+628111222333');
      expect(user.needsPhone, isFalse);
    });

    test('extracts detail error message on 400', () async {
      await store.setToken('active-token');
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'detail': 'Format nomor HP salah.'}),
          400,
        );
      });

      final client = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );

      await expectLater(
        () => client.submitPhone('123'),
        throwsA(
          isA<AuthApiException>().having(
            (e) => e.message,
            'message',
            'Format nomor HP salah.',
          ),
        ),
      );
    });

    test('extracts errors map message on 400', () async {
      await store.setToken('active-token');
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'errors': {
              'phone_number': ['Nomor HP terlalu pendek.'],
            },
          }),
          400,
        );
      });

      final client = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );

      await expectLater(
        () => client.submitPhone('123'),
        throwsA(
          isA<AuthApiException>().having(
            (e) => e.message,
            'message',
            'Nomor HP terlalu pendek.',
          ),
        ),
      );
    });
  });

  group('AuthApiClient.updateProfile', () {
    test(
      'posts profile fields with Bearer token and returns updated user',
      () async {
        await store.setToken('profile-token');
        http.Request? captured;
        final mockClient = MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode(
              _userPayload(
                firstName: 'Siti',
                lastName: 'Rahma',
                phoneNumber: '+6281999888777',
              ),
            ),
            200,
          );
        });

        final client = AuthApiClient(
          client: mockClient,
          baseUri: baseUri,
          store: store,
        );

        final user = await client.updateProfile(
          firstName: 'Siti',
          lastName: 'Rahma',
          phoneNumber: '+6281999888777',
        );

        expect(captured?.method, 'POST');
        expect(
          captured?.url.toString(),
          'http://10.0.2.2:8000/auth/api/profile/',
        );
        expect(captured?.headers['Authorization'], 'Bearer profile-token');
        expect(jsonDecode(captured!.body), {
          'first_name': 'Siti',
          'last_name': 'Rahma',
          'phone_number': '+6281999888777',
        });
        expect(user.firstName, 'Siti');
        expect(user.lastName, 'Rahma');
        expect(user.phoneNumber, '+6281999888777');
      },
    );

    test('extracts errors map message on 400', () async {
      await store.setToken('profile-token');
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'errors': {
              'phone_number': ['Nomor HP tidak valid.'],
            },
          }),
          400,
        );
      });

      final client = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );

      await expectLater(
        () => client.updateProfile(
          firstName: 'Siti',
          lastName: 'Rahma',
          phoneNumber: '123',
        ),
        throwsA(
          isA<AuthApiException>()
              .having((e) => e.message, 'message', 'Nomor HP tidak valid.')
              .having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
    });
  });

  group('AuthApiClient.logout', () {
    test('sends Bearer header and clears store', () async {
      await store.setToken('logout-token');
      http.Request? captured;
      final mockClient = MockClient((request) async {
        captured = request;
        return http.Response('', 204);
      });

      final client = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );

      await client.logout();

      expect(captured?.method, 'POST');
      expect(captured?.url.toString(), 'http://10.0.2.2:8000/auth/api/logout/');
      expect(captured?.headers['Authorization'], 'Bearer logout-token');
      expect(await store.getToken(), isNull);
    });

    test('clears store and never throws on 500 error', () async {
      await store.setToken('logout-token');
      final mockClient = MockClient((request) async {
        return http.Response('Server Error', 500);
      });

      final client = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );

      await client.logout();

      expect(await store.getToken(), isNull);
    });

    test('clears store and never throws on network error', () async {
      await store.setToken('logout-token');
      final mockClient = MockClient((request) async {
        throw http.ClientException('Network unreachable');
      });

      final client = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );

      await client.logout();

      expect(await store.getToken(), isNull);
    });
  });
}
