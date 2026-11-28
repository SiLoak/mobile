import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/navigation/shell_destination.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/models/user_role.dart';
import 'package:siloak_mobile/core/session/session_scope.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key, required this.destinations});

  final List<ShellDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final theme = Theme.of(context);
    final currentPath = GoRouterState.of(context).uri.path;

    return Drawer(
      backgroundColor: AppColors.page,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: AppColors.brandGradient,
              ),
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Container(
                    height: 52,
                    width: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppSpacing.radius),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: Image.asset('assets/images/mascot.png'),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SiLoak',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          session.role?.label ?? '',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.76),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.xs,
                    ),
                    child: Text('Menu', style: theme.textTheme.bodySmall),
                  ),
                  for (final destination in destinations)
                    _DrawerTile(
                      icon: destination.icon,
                      label: destination.label,
                      selected: currentPath == destination.path,
                      onTap: () {
                        Navigator.pop(context);
                        context.go(destination.path);
                      },
                    ),
                  if (session.role == UserRole.giver) ...[
                    _DrawerTile(
                      icon: Icons.history_rounded,
                      label: 'Riwayat',
                      selected: currentPath == AppRoutes.history,
                      onTap: () {
                        Navigator.pop(context);
                        context.push(AppRoutes.history);
                      },
                    ),
                    _DrawerTile(
                      icon: Icons.location_on_outlined,
                      label: 'Titik pengumpulan',
                      selected: currentPath == AppRoutes.location,
                      onTap: () {
                        Navigator.pop(context);
                        context.push(AppRoutes.location);
                      },
                    ),
                  ],
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.xs,
                    ),
                    child: Text('Informasi', style: theme.textTheme.bodySmall),
                  ),
                  _DrawerTile(
                    icon: Icons.description_outlined,
                    label: 'Syarat & Ketentuan',
                    selected: currentPath == AppRoutes.terms,
                    onTap: () {
                      Navigator.pop(context);
                      context.push(AppRoutes.terms);
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.privacy_tip_outlined,
                    label: 'Kebijakan Privasi',
                    selected: currentPath == AppRoutes.privacy,
                    onTap: () {
                      Navigator.pop(context);
                      context.push(AppRoutes.privacy);
                    },
                  ),
                ],
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.page),
              child: OutlinedButton.icon(
                onPressed: () async {
                  final authClient = SessionScope.authOf(context);
                  Navigator.pop(context);
                  await authClient.logout();
                  session.signOut();
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  side: const BorderSide(color: AppColors.border),
                ),
                icon: const Icon(Icons.logout_rounded, size: 20),
                label: const Text('Keluar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      child: ListTile(
        dense: true,
        selected: selected,
        selectedTileColor: AppColors.activePill,
        selectedColor: AppColors.navy,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        ),
        leading: Icon(icon, size: 22),
        title: Text(
          label,
          style: TextStyle(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            fontSize: 14,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}
