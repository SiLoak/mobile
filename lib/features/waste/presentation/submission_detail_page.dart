import 'package:flutter/material.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';

class SubmissionDetailPage extends StatelessWidget {
  const SubmissionDetailPage({super.key, required this.submissionId});

  final String submissionId;

  @override
  Widget build(BuildContext context) {
    return FeaturePlaceholder(
      title: 'Detail setoran #$submissionId',
      description: 'Rincian barang, status pengajuan, hasil penimbangan, dan insentif setoran.',
      icon: Icons.receipt_long_outlined,
      sections: const [
        'Status pengajuan dan titik pengumpulan',
        'Rincian barang dan berat aktual',
        'Ringkasan insentif',
        'Aksi ubah atau batalkan pengajuan',
      ],
    );
  }
}
