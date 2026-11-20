import 'package:flutter/material.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';

class WithdrawPage extends StatelessWidget {
  const WithdrawPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      title: 'Tarik saldo',
      description:
          'Formulir penarikan saldo ke rekening bank atau dompet digital.',
      icon: Icons.arrow_outward_rounded,
      sections: [
        'Pilihan tujuan penarikan',
        'Nama pemilik rekening dan nomor rekening',
        'Nominal penarikan',
        'Rincian biaya transfer dan layanan',
        'Status pengajuan penarikan',
      ],
    );
  }
}
