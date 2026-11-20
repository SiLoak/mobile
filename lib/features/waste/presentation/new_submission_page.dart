import 'package:flutter/material.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';

class NewSubmissionPage extends StatelessWidget {
  const NewSubmissionPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      title: 'Pengajuan setoran',
      description: 'Formulir untuk memilih jenis barang, titik pengumpulan, dan alokasi insentif.',
      icon: Icons.recycling_rounded,
      sections: [
        'Daftar jenis barang dan perkiraan berat',
        'Pilihan antar sendiri atau minta dijemput',
        'Pemilihan titik pengumpulan',
        'Pilihan terima insentif atau donasikan',
        'Ringkasan perkiraan insentif',
      ],
    );
  }
}
