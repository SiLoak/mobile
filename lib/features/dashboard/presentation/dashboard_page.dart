import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/location/presentation/nearest_point_card.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PageBody(
      children: [
        PageHeader(
          eyebrow: 'Ruang penyetor',
          title: 'Halo, Penyetor!',
          description: 'Siap mengelola barang bekas hari ini?',
        ),
        _BalanceCard(onTap: () => context.go(AppRoutes.wallet)),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                icon: Icons.scale_outlined,
                label: 'Total berat disetor',
                value: 'Belum tersedia',
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MetricCard(
                icon: Icons.local_shipping_outlined,
                label: 'Pickup aktif',
                value: 'Belum ada',
              ),
            ),
          ],
        ),
        const SectionTitle(title: 'Mau ngapain hari ini?'),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: 156,
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
          ),
          children: [
            _QuickActionCard(
              icon: Icons.directions_walk_rounded,
              title: 'Antar sendiri',
              description: 'Bawa barang ke titik pengumpulan.',
              onTap: () => context.push(AppRoutes.wasteNew),
            ),
            _QuickActionCard(
              icon: Icons.local_shipping_rounded,
              title: 'Minta dijemput',
              description: 'Petugas menjemput barang dari rumah.',
              onTap: () => context.push(AppRoutes.pickupNew),
            ),
            _QuickActionCard(
              icon: Icons.location_on_rounded,
              title: 'Cari titik',
              description: 'Temukan titik pengumpulan terdekat.',
              onTap: () => context.push(AppRoutes.location),
            ),
            _QuickActionCard(
              icon: Icons.volunteer_activism_rounded,
              title: 'Donasikan',
              description: 'Salurkan saldo insentifmu.',
              onTap: () => context.push(AppRoutes.walletDonate),
            ),
          ],
        ),
        const SectionTitle(title: 'Titik terdekat'),
        const NearestPointCard(),
        const SectionTitle(title: 'Pickup aktif'),
        AppCard(
          child: EmptyState(
            icon: Icons.local_shipping_outlined,
            title: 'Belum ada pickup aktif',
            message:
                'Buat permintaan pickup dan pantau statusnya dari halaman ini.',
            action: FilledButton(
              onPressed: () => context.push(AppRoutes.pickupNew),
              child: const Text('Minta dijemput'),
            ),
          ),
        ),
        const SectionTitle(title: 'Aktivitas terbaru'),
        AppCard(
          child: Column(
            children: [
              EmptyState(
                icon: Icons.recycling_outlined,
                title: 'Belum ada aktivitas',
                message:
                    'Setoran dan pickup yang kamu buat akan muncul di sini.',
                action: TextButton(
                  onPressed: () => context.push(AppRoutes.history),
                  child: const Text('Lihat riwayat'),
                ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  'Data aktivitas akan dimuat dari modul waste dan pickup.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: AppColors.brandGradient,
          borderRadius: BorderRadius.circular(AppSpacing.radius),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Saldo insentif',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Belum tersedia',
                  style: theme.textTheme.headlineLarge?.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Lihat dompet',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    decoration: TextDecoration.underline,
                    decorationColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.blue, size: 22),
          const SizedBox(height: AppSpacing.sm),
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: const BoxDecoration(
              color: AppColors.container,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.blue, size: 20),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
