import 'package:flutter/material.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';

class NewPickupPage extends StatelessWidget {
  const NewPickupPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      title: 'Permintaan penjemputan',
      description: 'Formulir alamat, jadwal, kontak, dan jenis barang untuk penjemputan.',
      icon: Icons.local_shipping_rounded,
      sections: [
        'Pencarian alamat dan titik lokasi',
        'Detail alamat dan nomor HP',
        'Pilihan tanggal dan rentang waktu',
        'Daftar jenis barang dan perkiraan berat',
        'Pilihan alokasi insentif',
      ],
    );
  }
}
