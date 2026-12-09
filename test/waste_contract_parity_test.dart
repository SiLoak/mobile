import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:siloak_mobile/features/waste/domain/collection_point.dart';
import 'package:siloak_mobile/features/waste/domain/incentive_preference.dart';
import 'package:siloak_mobile/features/waste/domain/submission.dart';
import 'package:siloak_mobile/features/waste/domain/submission_draft.dart';
import 'package:siloak_mobile/features/waste/domain/submission_item.dart';
import 'package:siloak_mobile/features/waste/domain/submission_status.dart';
import 'package:siloak_mobile/features/waste/domain/waste_type.dart';

const _createdSubmissionJson = '''
{
  "id": 1,
  "status": "pending",
  "incentive_allocation": "donation",
  "collection_point": {
    "id": 54,
    "name": "Depo Capture",
    "address": "Jl. Raya Pasar Minggu No. 14",
    "operating_hours": "08.00 - 16.00 WIB",
    "latitude": "-6.284000",
    "longitude": "106.845000"
  },
  "collection_point_id": 54,
  "created_at": "2026-12-09T19:28:12.784906+07:00",
  "updated_at": "2026-12-09T19:28:12.784919+07:00",
  "estimated_weight": "3.50",
  "actual_weight": null,
  "estimated_reward": "17500.00",
  "actual_reward": null,
  "items": [
    {
      "id": 1,
      "waste_type": {
        "id": 60,
        "name": "Kardus Capture",
        "category": "Kertas",
        "rate_per_kg": "5000.00",
        "is_active": true
      },
      "waste_type_id": 60,
      "estimated_weight": "3.50",
      "actual_weight": null,
      "unit_rate_snapshot": "5000.00",
      "estimated_subtotal": "17500.00",
      "actual_subtotal": null
    }
  ]
}
''';

const _wasteTypeJson = '''
[
  {
    "id": 60,
    "name": "Kardus Capture",
    "category": "Kertas",
    "rate_per_kg": "5000.00",
    "is_active": true
  }
]
''';

void main() {
  test('parses the live backend submission payload', () {
    final submission = Submission.fromJson(
      jsonDecode(_createdSubmissionJson) as Map<String, dynamic>,
    );

    expect(submission.id, '1');
    expect(submission.status, SubmissionStatus.pending);
    expect(submission.incentivePreference, IncentivePreference.donation);
    expect(submission.collectionPointId, '54');
    expect(submission.estimatedWeightKg, 3.5);
    expect(submission.actualWeightKg, 0);
    expect(submission.estimatedIncentiveAmount, 17500);
    expect(submission.finalIncentiveAmount, isNull);
    expect(submission.canBeEdited, isTrue);
    expect(submission.canBeCanceled, isTrue);

    final point = submission.collectionPoint;
    expect(point, isA<CollectionPoint>());
    expect(point!.name, 'Depo Capture');
    expect(point.latitude, closeTo(-6.284, 0.0001));
    expect(point.longitude, closeTo(106.845, 0.0001));
    expect(point.operatingHours, '08.00 - 16.00 WIB');

    final item = submission.items.single;
    expect(item.wasteTypeId, '60');
    expect(item.estimatedWeightKg, 3.5);
    expect(item.reportedEstimatedIncentive, 17500);
    expect(item.wasteType!.name, 'Kardus Capture');
    expect(item.wasteType!.pricePerKg, 5000);
    expect(item.estimatedValue, 17500);
  });

  test('parses the live backend waste type payload', () {
    final raw = jsonDecode(_wasteTypeJson) as List<dynamic>;
    final wasteType = WasteType.fromJson(
      Map<String, dynamic>.from(raw.single as Map),
    );

    expect(wasteType.id, '60');
    expect(wasteType.name, 'Kardus Capture');
    expect(wasteType.category, 'Kertas');
    expect(wasteType.pricePerKg, 5000);
  });

  test('draft payload uses the keys the backend accepts', () {
    const draft = SubmissionDraft(
      items: [SubmissionItem(wasteTypeId: '60', estimatedWeightKg: 3.5)],
      collectionPoint: CollectionPoint(id: '54', name: 'Depo Capture'),
      incentivePreference: IncentivePreference.donation,
    );

    final payload = draft.toJson();

    expect(payload['incentive_allocation'], 'donation');
    expect(payload['collection_point'], '54');
    expect(payload.containsKey('incentive_preference'), isFalse);
    expect(payload['items'], [
      {'waste_type': '60', 'estimated_weight': 3.5},
    ]);
  });
}
