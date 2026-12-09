import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/navigation/app_shell.dart';
import 'package:siloak_mobile/app/navigation/shell_destination.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/core/models/user_role.dart';
import 'package:siloak_mobile/core/session/session_controller.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/features/auth/presentation/login_page.dart';
import 'package:siloak_mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:siloak_mobile/features/history/presentation/history_page.dart';
import 'package:siloak_mobile/features/legal/presentation/legal_page.dart';
import 'package:siloak_mobile/features/location/presentation/location_page.dart';
import 'package:siloak_mobile/features/location/presentation/point_detail_page.dart';
import 'package:siloak_mobile/features/pickup/presentation/collector_dashboard_page.dart';
import 'package:siloak_mobile/features/pickup/presentation/collector_history_page.dart';
import 'package:siloak_mobile/features/pickup/presentation/collector_pickup_detail_page.dart';
import 'package:siloak_mobile/features/pickup/presentation/collector_tasks_page.dart';
import 'package:siloak_mobile/features/pickup/presentation/new_pickup_page.dart';
import 'package:siloak_mobile/features/pickup/presentation/pickup_detail_page.dart';
import 'package:siloak_mobile/features/pickup/presentation/pickup_page.dart';
import 'package:siloak_mobile/features/profile/presentation/edit_profile_page.dart';
import 'package:siloak_mobile/features/profile/presentation/profile_page.dart';
import 'package:siloak_mobile/features/wallet/presentation/donate_page.dart';
import 'package:siloak_mobile/features/wallet/presentation/transaction_detail_page.dart';
import 'package:siloak_mobile/features/wallet/presentation/wallet_page.dart';
import 'package:siloak_mobile/features/wallet/presentation/withdraw_page.dart';
import 'package:siloak_mobile/features/waste/presentation/edit_submission_page.dart';
import 'package:siloak_mobile/features/waste/presentation/new_submission_page.dart';
import 'package:siloak_mobile/features/waste/presentation/submission_detail_page.dart';
import 'package:siloak_mobile/features/waste/presentation/waste_history_page.dart';
import 'package:siloak_mobile/features/waste/presentation/waste_page.dart';

class AppRouter {
  AppRouter({required SessionController session}) : _session = session {
    router = GoRouter(
      navigatorKey: _rootNavigatorKey,
      initialLocation: AppRoutes.login,
      refreshListenable: session,
      redirect: _guard,
      routes: _routes,
    );
  }

  final SessionController _session;
  final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  late final GoRouter router;

  String? _guard(BuildContext context, GoRouterState state) {
    final path = state.uri.path;
    final isPublic =
        path == AppRoutes.login ||
        path == AppRoutes.terms ||
        path == AppRoutes.privacy;

    if (!_session.isSignedIn) {
      return isPublic ? null : AppRoutes.login;
    }

    final isCollector = _session.role == UserRole.collector;
    final inCollectorArea =
        path == AppRoutes.collector ||
        path.startsWith('${AppRoutes.collector}/');

    if (isCollector && !inCollectorArea && !isPublic) {
      return AppRoutes.collector;
    }
    if (!isCollector && inCollectorArea) {
      return AppRoutes.home;
    }
    if (path == AppRoutes.login) {
      return isCollector ? AppRoutes.collector : AppRoutes.home;
    }
    return null;
  }

  List<RouteBase> get _routes => [
    GoRoute(
      path: AppRoutes.login,
      builder: (context, state) => const LoginPage(),
    ),
    GoRoute(
      path: AppRoutes.terms,
      builder: (context, state) =>
          const LegalPage(document: LegalDocument.terms),
    ),
    GoRoute(
      path: AppRoutes.privacy,
      builder: (context, state) =>
          const LegalPage(document: LegalDocument.privacy),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => AppShell(
        navigationShell: navigationShell,
        destinations: giverDestinations,
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.home,
              builder: (context, state) => const DashboardPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.waste,
              builder: (context, state) => const WastePage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.pickup,
              builder: (context, state) => const PickupPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.wallet,
              builder: (context, state) => const WalletPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.profile,
              builder: (context, state) => const ProfilePage(),
            ),
          ],
        ),
      ],
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => AppShell(
        navigationShell: navigationShell,
        destinations: collectorDestinations,
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.collector,
              builder: (context, state) => const CollectorDashboardPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.collectorTasks,
              builder: (context, state) => const CollectorTasksPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.collectorHistory,
              builder: (context, state) => const CollectorHistoryPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.collectorProfile,
              builder: (context, state) => const ProfilePage(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.wasteNew,
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => StandalonePage(
        title: 'Setor Loak',
        child: NewSubmissionPage(
          returnSubmissionIdOnSuccess: state.extra == true,
        ),
      ),
    ),
    GoRoute(
      path: AppRoutes.wasteHistory,
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const StandalonePage(
        title: 'Riwayat setoran',
        child: WasteHistoryPage(),
      ),
    ),
    GoRoute(
      path: '/waste/:submissionId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => StandalonePage(
        title: 'Detail setoran',
        child: SubmissionDetailPage(
          submissionId: state.pathParameters['submissionId']!,
        ),
      ),
    ),
    GoRoute(
      path: '/waste/:submissionId/edit',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => StandalonePage(
        title: 'Ubah pengajuan',
        child: EditSubmissionPage(
          submissionId: state.pathParameters['submissionId']!,
        ),
      ),
    ),
    GoRoute(
      path: AppRoutes.pickupNew,
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const StandalonePage(
        title: 'Minta penjemputan',
        child: NewPickupPage(),
      ),
    ),
    GoRoute(
      path: '/pickup/:pickupId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => StandalonePage(
        title: 'Detail pickup',
        child: PickupDetailPage(pickupId: state.pathParameters['pickupId']!),
      ),
    ),
    GoRoute(
      path: AppRoutes.location,
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const StandalonePage(
        title: 'Titik pengumpulan',
        child: LocationPage(),
      ),
    ),
    GoRoute(
      path: '/location/:pointId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => StandalonePage(
        title: 'Detail titik',
        child: PointDetailPage(pointId: state.pathParameters['pointId']!),
      ),
    ),
    GoRoute(
      path: AppRoutes.history,
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) =>
          const StandalonePage(title: 'Riwayat', child: HistoryPage()),
    ),
    GoRoute(
      path: AppRoutes.profileEdit,
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) =>
          const StandalonePage(title: 'Ubah profil', child: EditProfilePage()),
    ),
    GoRoute(
      path: AppRoutes.walletWithdraw,
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) =>
          const StandalonePage(title: 'Tarik saldo', child: WithdrawPage()),
    ),
    GoRoute(
      path: AppRoutes.walletDonate,
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const StandalonePage(
        title: 'Donasikan insentif',
        child: DonatePage(),
      ),
    ),
    GoRoute(
      path: '/wallet/transactions/:transactionId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => StandalonePage(
        title: 'Detail transaksi',
        child: TransactionDetailPage(
          transactionId: state.pathParameters['transactionId']!,
        ),
      ),
    ),
    GoRoute(
      path: AppRoutes.collectorProfileEdit,
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) =>
          const StandalonePage(title: 'Ubah profil', child: EditProfilePage()),
    ),
    GoRoute(
      path: '/collector/pickup/:pickupId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => StandalonePage(
        title: 'Detail tugas',
        child: CollectorPickupDetailPage(
          pickupId: state.pathParameters['pickupId']!,
        ),
      ),
    ),
  ];
}
