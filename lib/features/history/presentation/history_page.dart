import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      children: [
        const PageHeader(
          title: 'Riwayat aktivitas',
          description: 'Pantau setoran langsung dan pickup dalam satu riwayat.',
        ),
        Row(
          children: const [
            Expanded(
              child: _SummaryCard(
                label: 'Total aktivitas',
                value: 'Belum tersedia',
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: _SummaryCard(
                label: 'Total berat',
                value: 'Belum tersedia',
              ),
            ),
          ],
        ),
        const _SummaryCard(
          label: 'Insentif terverifikasi',
          value: 'Belum tersedia',
        ),
        const SectionTitle(title: 'Semua aktivitas'),
        AppCard(
          child: EmptyState(
            icon: Icons.recycling_outlined,
            title: 'Belum ada aktivitas',
            message: 'Setoran dan permintaan pickup yang kamu buat akan muncul di sini.',
            action: FilledButton(
              onPressed: () => context.push(AppRoutes.wasteNew),
              child: const Text('Buat setoran pertama'),
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xs),
          Text(value, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}
