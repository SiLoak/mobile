import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';

/// "Buka" / "Tutup" pill with the server's opening label next to it.
class OpeningBadge extends StatelessWidget {
  const OpeningBadge({super.key, required this.isOpen, required this.label});

  final bool? isOpen;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (text, foreground, background) = switch (isOpen) {
      true => ('Buka', AppColors.success, AppColors.successBackground),
      false => ('Tutup', AppColors.danger, AppColors.dangerBackground),
      null => ('Jam belum tersedia', AppColors.textMuted, AppColors.surfaceSoft),
    };
    final detail = isOpen == null ? '' : _detail(label);

    return Wrap(
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            text,
            style: theme.textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (detail.isNotEmpty)
          Text(detail, style: theme.textTheme.bodySmall),
      ],
    );
  }

  /// "Tutup · buka Senin 08.00" → "buka Senin 08.00"; "Buka sampai 16.00" → "sampai 16.00".
  static String _detail(String label) {
    final trimmed = label.trim();
    if (trimmed.startsWith('Tutup · ')) return trimmed.substring('Tutup · '.length);
    if (trimmed.startsWith('Buka ')) return trimmed.substring('Buka '.length);
    if (trimmed == 'Tutup' || trimmed == 'Buka') return '';
    return trimmed;
  }
}
