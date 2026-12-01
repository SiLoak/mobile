import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/session/session_scope.dart'; 
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_detail.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_request.dart';

// ========== STATUS RULES ==========

class PickupStatus {
  PickupStatus._();
  static const pending = 'PENDING';
  static const assigned = 'ASSIGNED';
  static const onTheWay = 'ON_THE_WAY';
  static const arrived = 'ARRIVED';
  static const weighing = 'WEIGHING';
  static const completed = 'COMPLETED';
  static const cancelled = 'CANCELLED';
  static const failed = 'FAILED';
}

const Set<String> kFinalStatuses = {
  PickupStatus.completed,
  PickupStatus.cancelled,
  PickupStatus.failed,
};

int compareSchedule(PickupRequest a, PickupRequest b) {
  final byDate = a.scheduledDate.compareTo(b.scheduledDate);
  if (byDate != 0) return byDate;
  return a.timeSlot.compareTo(b.timeSlot);
}

String shortPickupId(String id) => id.length <= 8 ? id : id.substring(0, 8);

// ========== COLORS ==========

class PickupTone {
  const PickupTone({
    required this.panelBg,
    required this.panelBorder,
    required this.badgeBg,
    required this.badgeFg,
  });

  final Color panelBg;
  final Color panelBorder;
  final Color badgeBg;
  final Color badgeFg;

  static const amber = PickupTone(
    panelBg: Color(0xFFFFFBEB),
    panelBorder: Color(0xFFFDE68A),
    badgeBg: Color(0xFFFEF3C7),
    badgeFg: Color(0xFF92400E),
  );

  static const green = PickupTone(
    panelBg: Color(0xFFF0FDF4),
    panelBorder: Color(0xFFBBF7D0),
    badgeBg: Color(0xFFDCFCE7),
    badgeFg: Color(0xFF166534),
  );

  static const red = PickupTone(
    panelBg: Color(0xFFFEF2F2),
    panelBorder: Color(0xFFFECACA),
    badgeBg: Color(0xFFFEE2E2),
    badgeFg: Color(0xFF991B1B),
  );

  static const blue = PickupTone(
    panelBg: Color(0xFFEFF6FF),
    panelBorder: Color(0xFFBFDBFE),
    badgeBg: Color(0xFFDBEAFE),
    badgeFg: Color(0xFF1E40AF),
  );

  static PickupTone forStatus(String status) {
    switch (status) {
      case PickupStatus.pending:
        return amber;
      case PickupStatus.completed:
        return green;
      case PickupStatus.cancelled:
      case PickupStatus.failed:
        return red;
      default:
        return blue;
    }
  }
}

const Color kPickupDangerColor = Color(0xFFB91C1C);

// ========== FORMATTING ==========

const List<String> _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

const List<String> _monthsLong = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

const List<String> _weekdays = [
  'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
];

DateTime toWib(DateTime value) => value.toUtc().add(const Duration(hours: 7));

String formatDateShort(DateTime d) =>
  '${d.day} ${_monthsShort[d.month - 1]} ${d.year}';

String formatDateLong(DateTime d) =>
  '${_weekdays[d.weekday - 1]}, ${d.day} ${_monthsLong[d.month - 1]} ${d.year}';

String formatDateTime(DateTime value) {
  final d = toWib(value);
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '${formatDateShort(d)}, $hh:$mm';
}

String formatKg(double? value) =>
  value == null ? '–' : '${value.toStringAsFixed(2)} kg';

String formatRupiah(double value) {
  final digits = value.round().abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  final sign = value.round() < 0 ? '-' : '';
  return 'Rp $sign$buffer';
}

void signOutAfterUnauthorized(BuildContext context) {
  SessionScope.of(context).signOut();
}

String? describePickupError(Object e) {
  if (e is PickupApiException) {
    final code = e.statusCode;
    return code == null ? e.message : '${e.message} (HTTP $code)';
  }
  return kDebugMode ? '${e.runtimeType}: $e' : null;
}

// ========== WIDGETS ==========

class PickupStatusBadge extends StatelessWidget {
  const PickupStatusBadge({super.key, required this.label, required this.tone});

  final String label;
  final PickupTone tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tone.badgeBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: tone.badgeFg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class PickupLoadingRow extends StatelessWidget {
  const PickupLoadingRow({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class PickupErrorRow extends StatelessWidget {
  const PickupErrorRow({
    super.key,
    required this.text,
    required this.onRetry,
    this.detail,
  });

  final String text;
  final String? detail;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: textTheme.bodySmall),
        if (detail != null && detail!.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(detail!, style: textTheme.bodySmall),
        ],
        TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
      ],
    );
  }
}

Future<bool> confirmPickupAction(
  BuildContext context, {
  required String message,
  String confirmLabel = 'Ya, lanjutkan',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

class PickupStatusPanel extends StatelessWidget {
  const PickupStatusPanel({required this.detail});

  final PickupDetail detail;

  static IconData _icon(String status) {
    switch (status) {
      case PickupStatus.pending:
        return Icons.hourglass_empty_rounded;
      case PickupStatus.assigned:
        return Icons.assignment_ind_outlined;
      case PickupStatus.onTheWay:
        return Icons.local_shipping_outlined;
      case PickupStatus.arrived:
        return Icons.place_outlined;
      case PickupStatus.weighing:
        return Icons.scale_outlined;
      case PickupStatus.completed:
        return Icons.check_circle_outline_rounded;
      default:
        return Icons.cancel_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tone = PickupTone.forStatus(detail.status);
    final textTheme = Theme.of(context).textTheme;
    final endDate = detail.status == PickupStatus.completed
      ? detail.completedAt
      : detail.status == PickupStatus.cancelled
        ? detail.cancelledAt
        : null;
    final endLabel = detail.status == PickupStatus.completed ? 'Selesai pada' : 'Dibatalkan pada';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tone.panelBg,
        border: Border.all(color: tone.panelBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_icon(detail.status), color: tone.badgeFg, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'STATUS PENJEMPUTAN',
                  style: textTheme.labelSmall?.copyWith(color: tone.badgeFg),
                ),
                Text(
                  detail.statusDisplay,
                  style: textTheme.titleLarge?.copyWith(color: tone.badgeFg),
                ),
                if (detail.statusMessage.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(detail.statusMessage, style: textTheme.bodyMedium),
                ],
                if (endDate != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '$endLabel ${formatDateTime(endDate)}',
                    style: textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PickupReasonCard extends StatelessWidget {
  const PickupReasonCard({required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PickupTone.red.panelBg,
        border: Border.all(color: PickupTone.red.panelBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        reason,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: PickupTone.red.badgeFg,
        ),
      ),
    );
  }
}

class PickupErrorBanner extends StatelessWidget {
  const PickupErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PickupTone.red.panelBg,
        border: Border.all(color: PickupTone.red.panelBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: PickupTone.red.badgeFg, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: PickupTone.red.badgeFg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PickupInfoRow extends StatelessWidget {
  const PickupInfoRow({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: textTheme.bodySmall),
            Text(
              value,
              style: textTheme.bodyMedium?.copyWith(
                decoration: onTap == null ? null : TextDecoration.underline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PickupRewardBlock extends StatelessWidget {
  const PickupRewardBlock({super.key, required this.detail});

  final PickupDetail detail;

  @override
  Widget build(BuildContext context) {
    final d = detail;
    final textTheme = Theme.of(context).textTheme;
    final String title;
    final String? amount;
    final String note;

    if (d.status == PickupStatus.completed) {
      amount = d.actualReward == null ? null : formatRupiah(d.actualReward!);
      if (d.payoutPending) {
        title = 'Penimbangan selesai · menunggu verifikasi admin';
        note = d.actualReward == null
          ? 'Tarif belum tersedia untuk menghitung insentif.'
          : 'Insentif akan diproses setelah diverifikasi.';
      } else {
        title = d.incentiveAllocation == 'wallet'
          ? 'Insentif telah dikirim ke wallet'
          : 'Insentif telah dicatat sebagai donasi';
        note = d.actualReward == null
          ? 'Pickup selesai diverifikasi, tetapi nilai insentif belum tersedia.'
          : '';
      }
    } else {
      title = 'Perkiraan insentif';
      amount = d.estimatedReward == null ? null : formatRupiah(d.estimatedReward!);
      note = 'Nilai akhir mengikuti hasil penimbangan.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: textTheme.bodySmall),
        if (amount != null) Text(amount, style: textTheme.titleLarge),
        if (note.isNotEmpty) Text(note, style: textTheme.bodySmall),
      ],
    );
  }
}

class PickupHistoryCard extends StatelessWidget {
  const PickupHistoryCard({super.key, required this.detail});

  final PickupDetail detail;

  @override
  Widget build(BuildContext context) {
    if (detail.statusHistory.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.history_rounded,
          title: 'Belum ada riwayat',
          message: 'Perubahan status akan tercatat di sini.',
        ),
      );
    }
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final e in detail.statusHistory)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.newStatusDisplay, style: textTheme.titleSmall),
                  Text(
                    [
                      formatDateTime(e.createdAt),
                      if (e.changedByName != null && e.changedByName!.isNotEmpty)
                        e.changedByName!,
                    ].join(' · '),
                    style: textTheme.bodySmall,
                  ),
                  if (e.note.isNotEmpty) Text(e.note, style: textTheme.bodySmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}