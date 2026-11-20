import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';

class LocationPage extends StatelessWidget {
  const LocationPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PageBody(
      children: [
        const PageHeader(
          title: 'Titik pengumpulan',
          description: 'Temukan titik pengumpulan terdekat beserta alamat dan jam operasional.',
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Container(
            height: 180,
            decoration: BoxDecoration(
              color: AppColors.container,
              borderRadius: BorderRadius.circular(AppSpacing.radius),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.map_outlined, size: 36, color: AppColors.blue),
                const SizedBox(height: AppSpacing.sm),
                Text('Peta OpenStreetMap', style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  'Akan dimuat di area ini.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Pencarian dan filter', style: theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(
                'Pencarian alamat, filter layanan, dan pencarian titik terdekat akan ditambahkan setelah integrasi lokasi.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SectionTitle(title: 'Daftar titik'),
        AppCard(
          child: EmptyState(
            icon: Icons.location_off_outlined,
            title: 'Belum ada data titik',
            message: 'Data titik pengumpulan akan dimuat dari modul lokasi.',
          ),
        ),
      ],
    );
  }
}
