import 'package:flutter/material.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';

class CollectorPickupDetailPage extends StatelessWidget {
  const CollectorPickupDetailPage({super.key, required this.pickupId});

  final String pickupId;

  @override
  Widget build(BuildContext context) {
    return FeaturePlaceholder(
      title: 'Tugas pickup #$pickupId',
      description: 'Detail alamat, kontak, jadwal, rincian barang, dan aksi status untuk petugas.',
      icon: Icons.assignment_turned_in_outlined,
      sections: const [
        'Status dan riwayat penugasan',
        'Alamat dan kontak pemberi barang',
        'Rincian barang dan perkiraan berat',
        'Aksi ambil tugas dan perbarui status',
        'Formulir penimbangan aktual',
      ],
    );
  }
}
