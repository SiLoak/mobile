// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/features/waste/domain/submission.dart';
import 'package:siloak_mobile/features/waste/domain/submission_status.dart';
import 'package:siloak_mobile/features/waste/presentation/submission_status_badge.dart';

class SubmissionCard extends StatelessWidget {
  const SubmissionCard({
    super.key,
    required this.submission,
    required this.onTap,
  });

  final Submission submission;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weight =
        submission.status == SubmissionStatus.verified &&
            submission.hasActualWeight
        ? submission.actualWeightKg
        : submission.estimatedWeightKg;
    final weightLabel =
        submission.status == SubmissionStatus.verified &&
            submission.hasActualWeight
        ? 'Berat aktual'
        : 'Berat perkiraan';

    return AppCard(
      key: ValueKey('submission-card-${submission.id}'),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.recycling_outlined, size: 22),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  submission.id.isEmpty
                      ? 'Setoran'
                      : 'Setoran #${submission.id}',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                SubmissionStatusBadge(status: submission.status),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${submission.items.length} jenis · $weightLabel ${_formatWeight(weight)} kg',
                  style: theme.textTheme.bodySmall,
                ),
                if (submission.collectionPoint?.name.trim().isNotEmpty ==
                    true) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    submission.collectionPoint!.name,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                if (submission.createdAt != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _formatDate(submission.createdAt!),
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }

  String _formatWeight(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  String _formatDate(DateTime value) {
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';
  }
}
