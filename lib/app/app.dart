import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/router/app_router.dart';
import 'package:siloak_mobile/app/theme/app_theme.dart';
import 'package:siloak_mobile/core/session/session_controller.dart';
import 'package:siloak_mobile/core/session/session_scope.dart';

class SiLoakApp extends StatefulWidget {
  const SiLoakApp({super.key});

  @override
  State<SiLoakApp> createState() => _SiLoakAppState();
}

class _SiLoakAppState extends State<SiLoakApp> {
  final SessionController _session = SessionController();
  late final AppRouter _router = AppRouter(session: _session);

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SessionScope(
      controller: _session,
      child: MaterialApp.router(
        title: 'SiLoak',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        routerConfig: _router.router,
      ),
    );
  }
}
