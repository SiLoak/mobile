import 'package:flutter_test/flutter_test.dart';
import 'package:siloak_mobile/features/history/domain/activity_history.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_request.dart';
import 'package:siloak_mobile/features/waste/domain/submission.dart';

Submission _submission(Map<String, dynamic> json) => Submission.fromJson(json);

PickupRequest _pickup(Map<String, dynamic> json) => PickupRequest.fromJson(json);

Map<String, dynamic> _verifiedSubmission() => {
  'id': 's-verified',
  'status': 'verified',
  'incentive_allocation': 'wallet',
  'collection_point': {'id': '4', 'name': 'Titik Uji'},
  'created_at': '2026-12-02T10:00:00Z',
  'actual_weight': 1.5,
  'actual_reward': 3000,
  'items': [
    {
      'waste_type': {'id': '1', 'name': 'Plastik', 'rate_per_kg': 2000},
      'estimated_weight': 2,
      'actual_weight': 1.5,
    },
  ],
};

Map<String, dynamic> _pendingSubmission() => {
  'id': 's-pending',
  'status': 'pending',
  'incentive_allocation': 'wallet',
  'collection_point': {'id': '4', 'name': 'Titik Uji'},
  'created_at': '2026-12-03T10:00:00Z',
  'items': [
    {
      'waste_type': {'id': '1', 'name': 'Plastik', 'rate_per_kg': 2000},
      'estimated_weight': 1,
    },
  ],
};

Map<String, dynamic> _canceledSubmission() => {
  'id': 's-canceled',
  'status': 'canceled',
  'incentive_allocation': 'wallet',
  'collection_point': {'id': '4', 'name': 'Titik Uji'},
  'created_at': '2026-12-01T10:00:00Z',
  'items': [
    {
      'waste_type': {'id': '1', 'name': 'Plastik', 'rate_per_kg': 2000},
      'estimated_weight': 1,
    },
  ],
};

Map<String, dynamic> _completedPickup() => {
  'id': 'p-completed',
  'status': 'COMPLETED',
  'status_display': 'Selesai',
  'scheduled_date': '2026-12-04T08:00:00Z',
  'time_slot': 'S0810',
  'time_slot_display': '08.00 - 10.00',
  'pickup_address': 'Jl. Mawar 1',
  'estimated_weight': 4,
  'actual_weight': 3.5,
  'estimated_reward': 4000,
  'actual_reward': 3500,
  'created_at': '2026-12-04T08:00:00Z',
  'completed_at': '2026-12-04T09:00:00Z',
  'verified_at': '2026-12-05T08:00:00Z',
};

Map<String, dynamic> _unverifiedPickup() => {
  'id': 'p-unverified',
  'status': 'COMPLETED',
  'status_display': 'Selesai',
  'scheduled_date': '2026-12-06T08:00:00Z',
  'time_slot': 'S0810',
  'time_slot_display': '08.00 - 10.00',
  'pickup_address': 'Jl. Kenanga 3',
  'estimated_weight': 2,
  'actual_weight': 2,
  'created_at': '2026-12-06T08:00:00Z',
  'completed_at': '2026-12-06T09:00:00Z',
};

Map<String, dynamic> _activePickup() => {
  'id': 'p-active',
  'status': 'PENDING',
  'status_display': 'Menunggu Penugasan',
  'scheduled_date': '2026-12-10T08:00:00Z',
  'time_slot': 'S0810',
  'time_slot_display': '08.00 - 10.00',
  'pickup_address': 'Jl. Melati 2',
  'estimated_weight': 2,
  'created_at': '2026-12-09T08:00:00Z',
};

ActivityHistory _fullHistory() => buildActivityHistory(
  submissions: [
    _submission(_verifiedSubmission()),
    _submission(_pendingSubmission()),
    _submission(_canceledSubmission()),
  ],
  pickups: [
    _pickup(_completedPickup()),
    _pickup(_unverifiedPickup()),
    _pickup(_activePickup()),
  ],
);

void main() {
  test('summarises verified weight and incentive across both sources', () {
    final history = _fullHistory();

    expect(history.summary.totalActivities, 6);
    expect(history.summary.totalActualWeightKg, closeTo(5.0, 1e-9));
    expect(history.summary.verifiedIncentive, closeTo(6500, 1e-9));
    expect(history.activePickupCount, 1);
    expect(history.activePickups.single.id, 'p-active');
  });

  test('orders entries newest first', () {
    final history = _fullHistory();

    expect(history.entries.first.id, 'p-active');
    expect(history.entries.last.id, 's-canceled');
    expect(history.entries.map((entry) => entry.id), [
      'p-active',
      'p-unverified',
      'p-completed',
      's-pending',
      's-verified',
      's-canceled',
    ]);
  });

  test('labels tones and incentives for each status', () {
    final history = _fullHistory();
    ActivityEntry entryOf(String id) =>
        history.entries.firstWhere((entry) => entry.id == id);

    final verified = entryOf('s-verified');
    expect(verified.tone, ActivityTone.success);
    expect(verified.incentive, 3000);
    expect(verified.weightLabel, 'Berat aktual');

    final canceled = entryOf('s-canceled');
    expect(canceled.tone, ActivityTone.danger);

    final unverified = entryOf('p-unverified');
    expect(unverified.tone, ActivityTone.pending);
    expect(unverified.statusLabel, contains('menunggu verifikasi insentif'));
    expect(unverified.incentive, isNull);
    expect(unverified.weightLabel, 'Berat aktual');

    final active = entryOf('p-active');
    expect(active.weightLabel, 'Berat perkiraan');
    expect(active.tone, ActivityTone.pending);
  });

  test('builds detail routes per activity kind', () {
    final history = _fullHistory();
    ActivityEntry entryOf(String id) =>
        history.entries.firstWhere((entry) => entry.id == id);

    expect(entryOf('s-verified').detailRoute, '/waste/s-verified');
    expect(entryOf('p-completed').detailRoute, '/pickup/p-completed');
  });
}