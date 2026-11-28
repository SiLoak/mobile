import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siloak_mobile/core/models/user_role.dart';
import 'package:siloak_mobile/core/session/session_controller.dart';
import 'package:siloak_mobile/core/session/session_scope.dart';
import 'package:siloak_mobile/features/auth/data/auth_api_client.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/auth/domain/session_user.dart';
import 'package:siloak_mobile/features/profile/presentation/edit_profile_page.dart';
import 'package:siloak_mobile/features/profile/presentation/profile_page.dart';

SessionUser _sampleUser({
  String firstName = 'Budi',
  String lastName = 'Santoso',
  String email = 'budi@example.com',
  String phoneNumber = '+628123456789',
  UserRole role = UserRole.giver,
}) {
  return SessionUser(
    id: 1,
    email: email,
    firstName: firstName,
    lastName: lastName,
    phoneNumber: phoneNumber,
    needsPhone: false,
    role: role,
    pictureUrl: null,
  );
}

void main() {
  final baseUri = Uri.parse('http://10.0.2.2:8000');
  const store = AuthSessionStore();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'ProfilePage displays user info and logs out via POST /auth/api/logout/',
    (tester) async {
      await store.setToken('session-token');
      http.Request? logoutRequest;
      final mockClient = MockClient((request) async {
        logoutRequest = request;
        return http.Response('', 204);
      });
      final authClient = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );
      final session = SessionController()..signIn(_sampleUser());

      await tester.pumpWidget(
        SessionScope(
          controller: session,
          authClient: authClient,
          child: const MaterialApp(home: Scaffold(body: ProfilePage())),
        ),
      );

      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('budi@example.com'), findsOneWidget);
      expect(find.text('+628123456789'), findsOneWidget);
      expect(find.text('Penyetor · Terhubung dengan Google'), findsOneWidget);
      expect(find.text('Mode kerangka'), findsNothing);

      final logoutButton = find.text('Keluar');
      await tester.scrollUntilVisible(logoutButton, 200);
      await tester.ensureVisible(logoutButton);
      await tester.pumpAndSettle();
      expect(find.text('Sesi akun'), findsOneWidget);
      expect(
        find.text('Masuk dengan Google sebagai Penyetor.'),
        findsOneWidget,
      );

      await tester.tap(logoutButton);
      await tester.pumpAndSettle();

      expect(logoutRequest?.method, 'POST');
      expect(
        logoutRequest?.url.toString(),
        'http://10.0.2.2:8000/auth/api/logout/',
      );
      expect(logoutRequest?.headers['Authorization'], 'Bearer session-token');
      expect(session.isSignedIn, isFalse);
      expect(session.user, isNull);
    },
  );

  testWidgets(
    'EditProfilePage prefills fields, submits updates, updates session, and pops',
    (tester) async {
      await store.setToken('session-token');
      http.Request? captured;
      final mockClient = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'id': 1,
            'email': 'budi@example.com',
            'first_name': 'Andi',
            'last_name': 'Wijaya',
            'phone_number': '+628987654321',
            'needs_phone': false,
            'role': 'giver',
            'picture_url': null,
          }),
          200,
        );
      });
      final authClient = AuthApiClient(
        client: mockClient,
        baseUri: baseUri,
        store: store,
      );
      final session = SessionController()..signIn(_sampleUser());

      await tester.pumpWidget(
        SessionScope(
          controller: session,
          authClient: authClient,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const Scaffold(body: EditProfilePage()),
                      ),
                    );
                  },
                  child: const Text('Buka edit'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka edit'));
      await tester.pumpAndSettle();

      final firstNameField = find.widgetWithText(TextField, 'Nama depan');
      final lastNameField = find.widgetWithText(TextField, 'Nama belakang');
      final phoneField = find.widgetWithText(TextField, 'Nomor HP');

      expect(
        tester.widget<TextField>(firstNameField).controller?.text,
        'Budi',
      );
      expect(
        tester.widget<TextField>(lastNameField).controller?.text,
        'Santoso',
      );
      expect(
        tester.widget<TextField>(phoneField).controller?.text,
        '+628123456789',
      );

      await tester.enterText(firstNameField, 'Andi');
      await tester.enterText(lastNameField, 'Wijaya');
      await tester.enterText(phoneField, '+628987654321');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(captured?.method, 'POST');
      expect(
        captured?.url.toString(),
        'http://10.0.2.2:8000/auth/api/profile/',
      );
      expect(captured?.headers['Authorization'], 'Bearer session-token');
      expect(jsonDecode(captured!.body), {
        'first_name': 'Andi',
        'last_name': 'Wijaya',
        'phone_number': '+628987654321',
      });
      expect(session.user?.firstName, 'Andi');
      expect(session.user?.lastName, 'Wijaya');
      expect(session.user?.phoneNumber, '+628987654321');
      expect(find.text('Buka edit'), findsOneWidget);
      expect(find.byType(EditProfilePage), findsNothing);
    },
  );

  testWidgets('EditProfilePage renders 400 error message on screen', (
    tester,
  ) async {
    await store.setToken('session-token');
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
    final authClient = AuthApiClient(
      client: mockClient,
      baseUri: baseUri,
      store: store,
    );
    final session = SessionController()..signIn(_sampleUser());

    await tester.pumpWidget(
      SessionScope(
        controller: session,
        authClient: authClient,
        child: const MaterialApp(home: Scaffold(body: EditProfilePage())),
      ),
    );

    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('Nomor HP tidak valid.'), findsOneWidget);
    expect(find.byType(EditProfilePage), findsOneWidget);
  });
}
