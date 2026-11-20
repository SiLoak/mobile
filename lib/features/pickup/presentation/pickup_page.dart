import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';

class PickupPage extends StatelessWidget {
  const PickupPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PageBody(
      children: [
        const PageHeader(
          title: 'Pickup Loak',
          description: 'Minta petugas menjemput barang bekas dari alamatmu dan pantau statusnya.',
        ),
        AppCard(
          child: EmptyState(
            icon: Icons.local_shipping_outlined,
            title: 'Belum ada pickup aktif',
            message:
                'Permintaan pickup yang sedang berjalan akan tampil di sini.',
            action: FilledButton(
              onPressed: () => context.push(AppRoutes.pickupNew),
              child: const Text('Minta penjemputan'),
            ),
          ),
        ),
        const SectionTitle(title: 'Cara kerja pickup'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StepRow(
                icon: Icons.edit_calendar_outlined,
                title: 'Ajukan alamat dan jadwal',
                description: 'Tentukan alamat penjemputan, nomor HP, tanggal, dan rentang waktu.',
              ),
              const Divider(height: AppSpacing.lg),
              _StepRow(
                icon: Icons.person_pin_circle_outlined,
                title: 'Petugas ditugaskan',
                description:
                    'Petugas pengangkut menerima tugas dan menuju lokasimu.',
              ),
              const Divider(height: AppSpacing.lg),
              _StepRow(
                icon: Icons.scale_outlined,
                title: 'Barang ditimbang',
                description: 'Berat aktual dicatat dan insentif diproses setelah verifikasi.',
              ),
            ],
          ),
        ),
        const SectionTitle(title: 'Riwayat pickup'),
        AppCard(
          child: EmptyState(
            icon: Icons.history_rounded,
            title: 'Belum ada riwayat pickup',
            message: 'Pickup yang selesai atau dibatalkan akan muncul di riwayat aktivitas.',
            action: TextButton(
              onPressed: () => context.push(AppRoutes.history),
              child: const Text('Lihat riwayat aktivitas'),
            ),
          ),
        ),
        Text(
          'Status pickup mengikuti alur dari permintaan hingga penimbangan dan verifikasi.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 36,
          width: 36,
          decoration: const BoxDecoration(
            color: AppColors.container,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: AppColors.blue),
        ),
        const SizedBox(width: AppSpacing.sm),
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
      ],
    );
  }
}
