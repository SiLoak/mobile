import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';

class CollectorDashboardPage extends StatelessWidget {
  const CollectorDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PageBody(
      children: [
        const PageHeader(
          eyebrow: 'Ruang petugas',
          title: 'Halo, Petugas!',
          description: 'Kelola permintaan pickup dan tugas penjemputanmu.',
        ),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                icon: Icons.assignment_outlined,
                label: 'Tugas hari ini',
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
        const SectionTitle(title: 'Antrean pickup'),
        AppCard(
          child: EmptyState(
            icon: Icons.pending_actions_outlined,
            title: 'Belum ada tugas',
            message:
                'Tugas yang ditugaskan kepadamu akan tampil di antrean ini.',
            action: OutlinedButton(
              onPressed: () => context.go(AppRoutes.collectorTasks),
              child: const Text('Lihat tugas saya'),
            ),
          ),
        ),
        const SectionTitle(title: 'Permintaan pickup baru'),
        AppCard(
          child: EmptyState(
            icon: Icons.add_task_outlined,
            title: 'Belum ada permintaan',
            message: 'Permintaan dari penyetor di wilayah tugasmu akan muncul di sini.',
          ),
        ),
        AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.history_rounded,
                color: AppColors.blue,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Riwayat tugas', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Lihat pickup yang sudah kamu selesaikan.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      onPressed: () => context.go(AppRoutes.collectorHistory),
                      child: const Text('Buka riwayat'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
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
