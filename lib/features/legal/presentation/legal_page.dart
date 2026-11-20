import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';

enum LegalDocument {
  terms('Syarat & Ketentuan', 'Ketentuan penggunaan layanan SiLoak.'),
  privacy(
    'Kebijakan Privasi',
    'Informasi tentang pengelolaan data akun SiLoak.',
  );

  const LegalDocument(this.title, this.summary);

  final String title;
  final String summary;
}

class LegalPage extends StatelessWidget {
  const LegalPage({super.key, required this.document});

  final LegalDocument document;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(document.title)),
      body: PageBody(
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(document.title, style: theme.textTheme.headlineSmall),
                const SizedBox(height: AppSpacing.md),
                Text(document.summary, style: theme.textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Untuk pertanyaan tentang akun atau layanan, hubungi support@siloak.id.',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.blue,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Naskah lengkap akan disamakan dengan halaman legal versi web.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
