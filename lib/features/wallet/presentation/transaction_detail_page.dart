import 'package:flutter/material.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';

class TransactionDetailPage extends StatelessWidget {
  const TransactionDetailPage({super.key, required this.transactionId});

  final String transactionId;

  @override
  Widget build(BuildContext context) {
    return FeaturePlaceholder(
      title: 'Transaksi #$transactionId',
      description: 'Rincian transaksi insentif, penarikan, atau donasi dompet.',
      icon: Icons.receipt_long_outlined,
      sections: const [
        'Jenis dan status transaksi',
        'Nominal dan tujuan transaksi',
        'Biaya transfer dan layanan',
        'Waktu transaksi dan referensi',
      ],
    );
  }
}
