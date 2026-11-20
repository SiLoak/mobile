import 'package:flutter/material.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';

class EditProfilePage extends StatelessWidget {
  const EditProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      title: 'Ubah profil',
      description: 'Formulir nama, email, dan nomor HP yang dipakai petugas untuk menghubungimu.',
      icon: Icons.manage_accounts_outlined,
      sections: [
        'Nama depan dan nama belakang',
        'Email akun Google',
        'Nomor HP yang bisa dihubungi',
        'Simpan perubahan profil',
      ],
    );
  }
}
