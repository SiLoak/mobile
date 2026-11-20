import 'package:flutter/material.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';

class EditSubmissionPage extends StatelessWidget {
  const EditSubmissionPage({super.key, required this.submissionId});

  final String submissionId;

  @override
  Widget build(BuildContext context) {
    return FeaturePlaceholder(
      title: 'Ubah setoran #$submissionId',
      description:
          'Formulir perubahan pengajuan yang masih menunggu penimbangan.',
      icon: Icons.edit_note_rounded,
      sections: const [
        'Ubah jenis barang dan perkiraan berat',
        'Ubah titik pengumpulan',
        'Ubah pilihan alokasi insentif',
        'Simpan perubahan atau batalkan pengajuan',
      ],
    );
  }
}
