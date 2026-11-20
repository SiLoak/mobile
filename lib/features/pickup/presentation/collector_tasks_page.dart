import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';

class CollectorTasksPage extends StatelessWidget {
  const CollectorTasksPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      children: [
        const PageHeader(
          title: 'Tugas saya',
          description:
              'Pickup yang sudah ditugaskan dan perlu kamu selesaikan.',
        ),
        AppCard(
          child: EmptyState(
            icon: Icons.assignment_outlined,
            title: 'Belum ada tugas',
            message: 'Ambil permintaan pickup dari beranda petugas untuk mulai bekerja.',
            action: FilledButton(
              onPressed: () => context.go(AppRoutes.collector),
              child: const Text('Cari permintaan'),
            ),
          ),
        ),
        const SectionTitle(title: 'Filter tugas'),
        AppCard(
          child: Text(
            'Filter berdasarkan status pickup akan tersedia setelah modul data terhubung.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
