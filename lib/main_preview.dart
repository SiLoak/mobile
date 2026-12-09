import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/pickup/presentation/collector_dashboard_page.dart';

const _devToken = String.fromEnvironment('DEV_TOKEN');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_devToken.isNotEmpty) {
    await const AuthSessionStore().setToken(_devToken);
  }

  Widget stub(String label) =>
      Scaffold(appBar: AppBar(title: Text(label)), body: Center(child: Text(label)));

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const Scaffold(
          body: CollectorDashboardPage(collectorName: 'Lee'),
        ),
      ),
      GoRoute(path: AppRoutes.collectorTasks, builder: (c, s) => stub('Tugas')),
      GoRoute(path: AppRoutes.collectorHistory, builder: (c, s) => stub('Riwayat')),
    ],
  );

  runApp(MaterialApp.router(
    debugShowCheckedModeBanner: false,
    // theme: <tema aplikasimu>, supaya PageBody dan AppCard tampil benar
    routerConfig: router,
  ));
}