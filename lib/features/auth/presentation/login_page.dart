import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/models/user_role.dart';
import 'package:siloak_mobile/core/session/session_scope.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = SessionScope.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradient,
                      borderRadius: BorderRadius.circular(AppSpacing.radius),
                    ),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset(
                                'assets/images/mascot.png',
                                height: 44,
                                width: 44,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Text(
                              'SiLoak',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Barang bekas jadi bermanfaat',
                          style: theme.textTheme.headlineLarge?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Setor di titik pengumpulan atau minta petugas menjemput, lalu pantau insentifmu.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.82),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Selamat datang di SiLoak',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Pilih peran untuk membuka kerangka navigasi aplikasi.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _RoleCard(
                    icon: Icons.recycling_rounded,
                    title: 'Masuk sebagai Penyetor',
                    description: 'Setor Loak, minta penjemputan, cari titik pengumpulan, dan lihat dompet.',
                    onTap: () => session.signIn(UserRole.giver),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _RoleCard(
                    icon: Icons.local_shipping_rounded,
                    title: 'Masuk sebagai Petugas',
                    description: 'Lihat permintaan pickup, kelola tugas, dan perbarui status penjemputan.',
                    onTap: () => session.signIn(UserRole.collector),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.construction_outlined,
                          color: AppColors.warning,
                          size: 20,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Mode kerangka. Autentikasi Google, sesi pengguna, dan data aplikasi belum diimplementasikan.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () => context.push(AppRoutes.terms),
                        child: const Text('Syarat & Ketentuan'),
                      ),
                      TextButton(
                        onPressed: () => context.push(AppRoutes.privacy),
                        child: const Text('Kebijakan Privasi'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            height: 44,
            width: 44,
            decoration: const BoxDecoration(
              color: AppColors.container,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.blue, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(description, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          const Icon(
            Icons.arrow_forward_rounded,
            color: AppColors.textMuted,
            size: 20,
          ),
        ],
      ),
    );
  }
}
