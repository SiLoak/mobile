import 'package:siloak_mobile/features/pickup/domain/pickup_request.dart';
import 'package:siloak_mobile/features/waste/domain/submission.dart';
import 'package:siloak_mobile/features/waste/domain/submission_status.dart';

enum ActivityKind { submission, pickup }

enum ActivityTone { success, pending, danger }

class ActivityEntry {
  const ActivityEntry({
    required this.kind,
    required this.id,
    required this.title,
    required this.kindLabel,
    required this.date,
    required this.statusLabel,
    required this.tone,
    required this.weightLabel,
    required this.weightKg,
    required this.incentive,
  });

  final ActivityKind kind;
  final String id;
  final String title;
  final String kindLabel;
  final DateTime date;
  final String statusLabel;
  final ActivityTone tone;
  final String weightLabel;
  final double weightKg;
  final double? incentive;

  String get detailRoute => kind == ActivityKind.submission
      ? '/waste/${Uri.encodeComponent(id)}'
      : '/pickup/${Uri.encodeComponent(id)}';
}

class ActivitySummary {
  const ActivitySummary({
    required this.totalActivities,
    required this.totalActualWeightKg,
    required this.verifiedIncentive,
  });

  final int totalActivities;
  final double totalActualWeightKg;
  final double verifiedIncentive;
}

class ActivityHistory {
  const ActivityHistory({
    required this.summary,
    required this.entries,
    required this.activePickups,
  });

  final ActivitySummary summary;
  final List<ActivityEntry> entries;
  final List<PickupRequest> activePickups;

  int get activePickupCount => activePickups.length;
}

const _completedStatus = 'COMPLETED';
const _cancelledStatus = 'CANCELLED';
const _failedStatus = 'FAILED';

bool _isActivePickup(PickupRequest pickup) =>
    pickup.status != _completedStatus &&
    pickup.status != _cancelledStatus &&
    pickup.status != _failedStatus;

ActivityHistory buildActivityHistory({
  required List<Submission> submissions,
  required List<PickupRequest> pickups,
}) {
  final entries = <ActivityEntry>[];

  for (final submission in submissions) {
    final verified = submission.status == SubmissionStatus.verified;
    final hasActual = submission.hasActualWeight;
    entries.add(
      ActivityEntry(
        kind: ActivityKind.submission,
        id: submission.id,
        title: submission.collectionPoint?.name ?? 'Titik pengumpulan',
        kindLabel: 'Antar sendiri',
        date: submission.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
        statusLabel: submission.status.label,
        tone: switch (submission.status) {
          SubmissionStatus.verified => ActivityTone.success,
          SubmissionStatus.canceled => ActivityTone.danger,
          _ => ActivityTone.pending,
        },
        weightLabel: hasActual ? 'Berat aktual' : 'Berat perkiraan',
        weightKg: hasActual
            ? submission.actualWeightKg
            : submission.estimatedWeightKg,
        incentive: verified ? submission.finalIncentiveAmount : null,
      ),
    );
  }

  for (final pickup in pickups) {
    final completed = pickup.status == _completedStatus;
    final verified = pickup.verifiedAt != null;
    final hasActual = completed && pickup.actualWeight != null;
    final statusLabel = completed && !verified
        ? 'Selesai · menunggu verifikasi insentif'
        : pickup.statusDisplay;
    entries.add(
      ActivityEntry(
        kind: ActivityKind.pickup,
        id: pickup.id,
        title: pickup.pickupAddress,
        kindLabel: 'Minta dijemput',
        date: pickup.createdAt ?? pickup.completedAt ?? pickup.scheduledDate,
        statusLabel: statusLabel,
        tone: switch (pickup.status) {
          _completedStatus =>
            verified ? ActivityTone.success : ActivityTone.pending,
          _cancelledStatus || _failedStatus => ActivityTone.danger,
          _ => ActivityTone.pending,
        },
        weightLabel: hasActual ? 'Berat aktual' : 'Berat perkiraan',
        weightKg: hasActual
            ? pickup.actualWeight!
            : (pickup.estimatedWeight ?? 0),
        incentive: verified
            ? (pickup.actualReward ?? pickup.estimatedReward)
            : null,
      ),
    );
  }

  entries.sort((first, second) => second.date.compareTo(first.date));

  var totalWeight = 0.0;
  var verifiedIncentive = 0.0;
  for (final submission in submissions) {
    if (submission.status != SubmissionStatus.verified) continue;
    if (submission.hasActualWeight) totalWeight += submission.actualWeightKg;
    verifiedIncentive += submission.finalIncentiveAmount ?? 0;
  }
  for (final pickup in pickups) {
    if (pickup.verifiedAt == null) continue;
    totalWeight += pickup.actualWeight ?? 0;
    verifiedIncentive += pickup.actualReward ?? 0;
  }

  final activePickups = pickups.where(_isActivePickup).toList()
    ..sort((first, second) {
      final byDate = first.scheduledDate.compareTo(second.scheduledDate);
      if (byDate != 0) return byDate;
      return first.timeSlot.compareTo(second.timeSlot);
    });

  return ActivityHistory(
    summary: ActivitySummary(
      totalActivities: entries.length,
      totalActualWeightKg: totalWeight,
      verifiedIncentive: verifiedIncentive,
    ),
    entries: entries,
    activePickups: activePickups,
  );
}
