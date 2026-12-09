// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/features/waste/domain/submission_status.dart';

class SubmissionStatusBadge extends StatelessWidget {
  const SubmissionStatusBadge({super.key, required this.status});

  final SubmissionStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (foreground, background, icon) = switch (status) {
      SubmissionStatus.pending => (
        AppColors.warning,
        AppColors.warningBackground,
        Icons.schedule_outlined,
      ),
      SubmissionStatus.verified => (
        AppColors.success,
        AppColors.successBackground,
        Icons.check_circle_outline,
      ),
      SubmissionStatus.canceled => (
        AppColors.danger,
        AppColors.dangerBackground,
        Icons.cancel_outlined,
      ),
      SubmissionStatus.unknown => (
        AppColors.textMuted,
        AppColors.surfaceSoft,
        Icons.help_outline,
      ),
    };

    return Semantics(
      label: 'Status: ${_statusLabel(status)}',
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: foreground),
            const SizedBox(width: AppSpacing.sm),
            Text(
              _statusLabel(status),
              style: theme.textTheme.labelLarge?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(SubmissionStatus value) {
    switch (value) {
      case SubmissionStatus.pending:
        return 'Menunggu Penimbangan';
      case SubmissionStatus.verified:
        return 'Terverifikasi';
      case SubmissionStatus.canceled:
        return 'Dibatalkan';
      case SubmissionStatus.unknown:
        return 'Status belum dikenal';
    }
  }
}
