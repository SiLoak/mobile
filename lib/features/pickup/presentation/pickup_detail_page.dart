import 'package:flutter/material.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';

class PickupDetailPage extends StatelessWidget {
  const PickupDetailPage({super.key, required this.pickupId});

  final String pickupId;

  @override
  Widget build(BuildContext context) {
    return FeaturePlaceholder(
      title: 'Detail pickup #$pickupId',
      description:
          'Status penjemputan, jadwal, alamat, rincian barang, dan insentif.',
      icon: Icons.local_shipping_outlined,
      sections: const [
        'Status dan riwayat penjemputan',
        'Jadwal dan lokasi penjemputan',
        'Petugas yang ditugaskan',
        'Rincian barang dan hasil penimbangan',
        'Aksi pembatalan pickup',
      ],
    );
  }
}
