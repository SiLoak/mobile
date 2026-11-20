import 'package:flutter/material.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';

class DonatePage extends StatelessWidget {
  const DonatePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      title: 'Donasikan insentif',
      description: 'Formulir donasi saldo insentif untuk program mitra SiLoak.',
      icon: Icons.volunteer_activism_rounded,
      sections: [
        'Nominal donasi',
        'Pesan atau dukungan',
        'Konfirmasi donasi',
        'Riwayat donasi',
      ],
    );
  }
}
