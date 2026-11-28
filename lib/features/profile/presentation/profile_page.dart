import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/models/user_role.dart';
import 'package:siloak_mobile/core/session/session_scope.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = SessionScope.of(context);
    final user = session.user;
    final isCollector = session.role == UserRole.collector;
    final editPath = isCollector
        ? AppRoutes.collectorProfileEdit
        : AppRoutes.profileEdit;
    final roleLabel = session.role?.label ?? 'Pengguna';
    final fullName = user == null
        ? ''
        : '${user.firstName} ${user.lastName}'.trim();
    final displayName = fullName.isNotEmpty
        ? fullName
        : (user != null && user.email.isNotEmpty)
        ? user.email
        : 'Akun ${session.role?.label ?? ''}';
    final emailText = user != null && user.email.isNotEmpty
        ? user.email
        : 'Email belum terhubung';
    final initialSource = fullName.isNotEmpty
        ? fullName
        : (user?.email ?? '').trim();
    final initial = initialSource.isNotEmpty
        ? initialSource.substring(0, 1).toUpperCase()
        : null;
    final pictureUrl = user?.pictureUrl;

    Widget buildFallbackAvatar() {
      return Container(
        height: 72,
        width: 72,
        decoration: const BoxDecoration(
          color: AppColors.container,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: initial != null
            ? Text(
                initial,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: AppColors.blue,
                  fontWeight: FontWeight.w700,
                ),
              )
            : const Icon(
                Icons.person_outline_rounded,
                color: AppColors.blue,
                size: 34,
              ),
      );
    }

    return PageBody(
      children: [
        const PageHeader(
          title: 'Profil',
          description: 'Atur informasi akun dan kontakmu.',
        ),
        AppCard(
          child: Column(
            children: [
              if (pictureUrl != null && pictureUrl.isNotEmpty)
                ClipOval(
                  child: Image.network(
                    pictureUrl,
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => buildFallbackAvatar(),
                  ),
                )
              else
                buildFallbackAvatar(),
              const SizedBox(height: AppSpacing.md),
              Text(displayName, style: theme.textTheme.titleLarge),
              const SizedBox(height: 2),
              Text(emailText, style: theme.textTheme.bodySmall),
              if (user != null) ...[
                const SizedBox(height: 2),
                Text(
                  user.phoneNumber.isNotEmpty
                      ? user.phoneNumber
                      : 'Nomor HP belum diisi',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: AppColors.container,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$roleLabel · Terhubung dengan Google',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SectionTitle(title: 'Menu akun'),
        AppCard(
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radius),
            child: Column(
              children: [
                _MenuTile(
                  icon: Icons.manage_accounts_outlined,
                  label: 'Ubah profil',
                  onTap: () => context.push(editPath),
                ),
                const Divider(),
                _MenuTile(
                  icon: Icons.history_rounded,
                  label: 'Riwayat aktivitas',
                  onTap: () {
                    if (isCollector) {
                      context.go(AppRoutes.collectorHistory);
                    } else {
                      context.push(AppRoutes.history);
                    }
                  },
                ),
                if (!isCollector) ...[
                  const Divider(),
                  _MenuTile(
                    icon: Icons.location_on_outlined,
                    label: 'Titik pengumpulan',
                    onTap: () => context.push(AppRoutes.location),
                  ),
                ],
                const Divider(),
                _MenuTile(
                  icon: Icons.description_outlined,
                  label: 'Syarat & Ketentuan',
                  onTap: () => context.push(AppRoutes.terms),
                ),
                const Divider(),
                _MenuTile(
                  icon: Icons.privacy_tip_outlined,
                  label: 'Kebijakan Privasi',
                  onTap: () => context.push(AppRoutes.privacy),
                ),
              ],
            ),
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sesi akun', style: theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(
                'Masuk dengan Google sebagai $roleLabel.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: () async {
                  final authClient = SessionScope.authOf(context);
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
            ],
          ),
        ),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppColors.blue, size: 22),
      title: Text(label, style: Theme.of(context).textTheme.bodyMedium),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textMuted,
      ),
      onTap: onTap,
    );
  }
}
