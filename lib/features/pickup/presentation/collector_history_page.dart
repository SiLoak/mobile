import 'package:flutter/material.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';

class CollectorHistoryPage extends StatelessWidget {
  const CollectorHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      children: [
        const PageHeader(
          title: 'Riwayat tugas',
          description:
              'Pickup yang sudah selesai, gagal, atau dibatalkan oleh petugas.',
        ),
        AppCard(
          child: EmptyState(
            icon: Icons.history_rounded,
            title: 'Belum ada riwayat',
            message: 'Tugas yang kamu selesaikan akan tercatat di halaman ini.',
          ),
        ),
      ],
    );
  }
}
