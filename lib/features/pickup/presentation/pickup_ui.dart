import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';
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