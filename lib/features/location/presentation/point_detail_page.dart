import 'package:flutter/material.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';

class PointDetailPage extends StatelessWidget {
  const PointDetailPage({super.key, required this.pointId});

  final String pointId;

  @override
  Widget build(BuildContext context) {
    return FeaturePlaceholder(
      title: 'Titik #$pointId',
      description: 'Detail alamat, jam operasional, layanan, dan aksi menuju titik pengumpulan.',
      icon: Icons.location_on_outlined,
      sections: const [
        'Nama dan alamat lengkap titik',
        'Jam operasional dan status buka',
        'Jenis layanan yang tersedia',
        'Aksi pilih titik atau lihat rute',
      ],
    );
  }
}
