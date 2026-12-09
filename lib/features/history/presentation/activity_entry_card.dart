import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/features/history/domain/activity_history.dart';
import 'package:siloak_mobile/features/wallet/domain/wallet_formatters.dart';

String formatWeightKg(double value) {
  if (value == value.roundToDouble()) return value.toStringAsFixed(0);
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

class ActivityEntryCard extends StatelessWidget {
  const ActivityEntryCard({
    super.key,
    required this.entry,
    required this.onTap,
  });

  final ActivityEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (foreground, background) = _toneColors(entry.tone);

    return AppCard(
      key: ValueKey('activity-${entry.kind.name}-${entry.id}'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 40,
                width: 40,
                decoration: const BoxDecoration(
                  color: AppColors.container,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  entry.kind == ActivityKind.submission
                      ? Icons.recycling_rounded
                      : Icons.local_shipping_rounded,
                  color: AppColors.blue,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${entry.kindLabel} · ${WalletFormatters.dateTime(entry.date)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                entry.statusLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${entry.weightLabel}: ${formatWeightKg(entry.weightKg)} kg',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              if (entry.incentive != null)
                Text(
                  WalletFormatters.rupiah(entry.incentive!),
                  style: theme.textTheme.titleMedium,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

(Color, Color) _toneColors(ActivityTone tone) {
  switch (tone) {
    case ActivityTone.success:
      return (AppColors.success, AppColors.successBackground);
    case ActivityTone.pending:
      return (AppColors.warning, AppColors.warningBackground);
    case ActivityTone.danger:
      return (AppColors.danger, AppColors.dangerBackground);
  }
}
