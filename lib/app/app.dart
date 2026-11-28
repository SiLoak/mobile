import 'dart:async';

import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/router/app_router.dart';
import 'package:siloak_mobile/app/theme/app_theme.dart';
import 'package:siloak_mobile/core/session/session_controller.dart';
import 'package:siloak_mobile/core/session/session_scope.dart';
import 'package:siloak_mobile/features/auth/data/auth_api_client.dart';

class SiLoakApp extends StatefulWidget {
  const SiLoakApp({super.key});

  @override
  State<SiLoakApp> createState() => _SiLoakAppState();
}

class _SiLoakAppState extends State<SiLoakApp> {
  final SessionController _session = SessionController();
  final AuthApiClient _authClient = AuthApiClient();
  late final AppRouter _router = AppRouter(session: _session);

  @override
  void initState() {
    super.initState();
    unawaited(_restoreSession());
  }

  Future<void> _restoreSession() async {
    try {
      final user = await _authClient.me();
      if (mounted && user != null) {
        _session.signIn(user);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _authClient.close();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SessionScope(
      controller: _session,
      authClient: _authClient,
      child: MaterialApp.router(
        title: 'SiLoak',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        routerConfig: _router.router,
      ),
    );
  }
}
