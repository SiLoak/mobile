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
import 'package:siloak_mobile/features/auth/domain/session_user.dart';
import 'package:siloak_mobile/features/auth/presentation/complete_profile_page.dart';
import 'package:siloak_mobile/features/auth/presentation/login_page.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('LoginPage with onLoginOverride signs in', (tester) async {
    final session = SessionController();
    final authClient = AuthApiClient(
      client: MockClient((_) async => http.Response('', 200)),
      baseUri: Uri.parse('http://10.0.2.2:8000'),
    );
    const expectedUser = SessionUser(
      id: 7,
      email: 'penyetor@example.com',
      firstName: 'Siti',
      lastName: 'Rahma',
      phoneNumber: '+628123456789',
      needsPhone: false,
      role: UserRole.giver,
    );

    await tester.pumpWidget(
      SessionScope(
        controller: session,
        authClient: authClient,
        child: MaterialApp(
          home: LoginPage(
            onLoginOverride: () async {
              session.signIn(expectedUser);
              return true;
            },
          ),
        ),
      ),
    );

    expect(session.isSignedIn, isFalse);
    await tester.tap(find.text('Masuk dengan Google'));
    await tester.pumpAndSettle();

    expect(session.isSignedIn, isTrue);
    expect(session.user?.email, 'penyetor@example.com');
    expect(session.role, UserRole.giver);
  });

  testWidgets('CompleteProfilePage shows error on invalid input', (
    tester,
  ) async {
    final session = SessionController();
    final authClient = AuthApiClient(
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({'detail': 'Nomor HP tidak valid.'}),
          400,
        );
      }),
      baseUri: Uri.parse('http://10.0.2.2:8000'),
    );

    await tester.pumpWidget(
      SessionScope(
        controller: session,
        authClient: authClient,
        child: const MaterialApp(home: CompleteProfilePage()),
      ),
    );

    await tester.enterText(find.byType(TextField), '123');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('Nomor HP tidak valid.'), findsOneWidget);
  });
}
