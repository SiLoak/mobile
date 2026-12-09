import 'package:flutter_test/flutter_test.dart';
import 'package:siloak_mobile/features/waste/domain/collection_point.dart';
import 'package:siloak_mobile/features/waste/domain/incentive_preference.dart';
import 'package:siloak_mobile/features/waste/domain/submission.dart';
import 'package:siloak_mobile/features/waste/domain/submission_draft.dart';
import 'package:siloak_mobile/features/waste/domain/submission_item.dart';
import 'package:siloak_mobile/features/waste/domain/submission_status.dart';
import 'package:siloak_mobile/features/waste/domain/waste_type.dart';

void main() {
  final plastic = WasteType(id: '1', name: 'Plastik', pricePerKg: 3000);
  final point = CollectionPoint(
    id: '10',
    name: 'Titik Fakultas',
    address: 'Depok',
  );

  test(
    'draft accepts exactly six unique waste types at one collection point',
    () {
      final items = List.generate(
        6,
        (index) => SubmissionItem(
          wasteTypeId: '${index + 1}',
          wasteType: WasteType(
            id: '${index + 1}',
            name: 'Jenis ${index + 1}',
            pricePerKg: 1000,
          ),
          estimatedWeightKg: 2,
        ),
      );

      final draft = SubmissionDraft(
        items: items,
        collectionPoint: point,
        incentivePreference: IncentivePreference.wallet,
      );

      expect(draft.validate().isValid, isTrue);
      expect(draft.estimatedTotalWeightKg, 12);
    },
  );

  test('draft accepts exactly one valid waste item', () {
    final draft = SubmissionDraft(
      items: [
        SubmissionItem(
          wasteTypeId: '1',
          wasteType: plastic,
          estimatedWeightKg: 2,
        ),
      ],
      collectionPoint: point,
      incentivePreference: IncentivePreference.wallet,
    );

    expect(draft.validate().isValid, isTrue);
    expect(draft.estimatedTotalWeightKg, 2);
  });

  test('draft rejects an empty waste item list', () {
    final draft = SubmissionDraft(
      items: const [],
      collectionPoint: point,
      incentivePreference: IncentivePreference.wallet,
    );

    expect(
      draft.validate().errors,
      contains('Tambahkan minimal satu jenis sampah.'),
    );
  });

  test('draft rejects duplicate types, zero weight, and missing point', () {
    final draft = SubmissionDraft(
      items: [
        SubmissionItem(
          wasteTypeId: '1',
          wasteType: plastic,
          estimatedWeightKg: 0,
        ),
        SubmissionItem(
          wasteTypeId: '1',
          wasteType: plastic,
          estimatedWeightKg: 1,
        ),
      ],
      collectionPoint: null,
      incentivePreference: IncentivePreference.donation,
    );

    final result = draft.validate();
    expect(result.isValid, isFalse);
    expect(result.errors, contains('Pilih satu titik pengumpulan.'));
    expect(result.errors, contains('Berat perkiraan harus lebih dari nol.'));
    expect(
      result.errors,
      contains('Jenis sampah tidak boleh dipilih lebih dari satu kali.'),
    );
  });

  test('draft rejects non-finite estimated weights', () {
    final draft = SubmissionDraft(
      items: [
        SubmissionItem(wasteTypeId: '1', estimatedWeightKg: double.nan),
        SubmissionItem(wasteTypeId: '2', estimatedWeightKg: double.infinity),
        SubmissionItem(
          wasteTypeId: '3',
          estimatedWeightKg: double.negativeInfinity,
        ),
      ],
      collectionPoint: point,
      incentivePreference: IncentivePreference.wallet,
    );

    expect(
      draft.validate().errors,
      contains('Berat perkiraan harus berupa angka yang valid.'),
    );
    expect(draft.validate().isValid, isFalse);
  });

  test('draft rejects more than six unique waste types', () {
    final draft = SubmissionDraft(
      items: List.generate(
        7,
        (index) => SubmissionItem(wasteTypeId: '$index', estimatedWeightKg: 1),
      ),
      collectionPoint: point,
      incentivePreference: IncentivePreference.wallet,
    );

    expect(
      draft.validate().errors,
      contains('Maksimal enam jenis sampah unik per pengajuan.'),
    );
  });

  test('draft rejects negative estimated weight', () {
    final draft = SubmissionDraft(
      items: [SubmissionItem(wasteTypeId: '1', estimatedWeightKg: -0.25)],
      collectionPoint: point,
      incentivePreference: IncentivePreference.wallet,
    );

    expect(
      draft.validate().errors,
      contains('Berat perkiraan harus lebih dari nol.'),
    );
  });

  test('draft accepts decimal and very small positive estimated weights', () {
    for (final weight in [0.125, 1e-12]) {
      final draft = SubmissionDraft(
        items: [SubmissionItem(wasteTypeId: '1', estimatedWeightKg: weight)],
        collectionPoint: point,
        incentivePreference: IncentivePreference.wallet,
      );

      expect(draft.validate().isValid, isTrue, reason: 'weight: $weight');
    }
  });

  test('draft validation reflects item additions, removals, and edits', () {
    final items = <SubmissionItem>[
      SubmissionItem(wasteTypeId: '1', estimatedWeightKg: 1),
    ];
    final draft = SubmissionDraft(
      items: items,
      collectionPoint: point,
      incentivePreference: IncentivePreference.wallet,
    );

    expect(draft.validate().isValid, isTrue);
    items.add(SubmissionItem(wasteTypeId: '2', estimatedWeightKg: -1));
    expect(draft.validate().isValid, isFalse);
    items.removeLast();
    expect(draft.validate().isValid, isTrue);
    items[0] = const SubmissionItem(wasteTypeId: '1', estimatedWeightKg: 0);
    expect(draft.validate().isValid, isFalse);
    items[0] = const SubmissionItem(wasteTypeId: '1', estimatedWeightKg: 0.5);
    expect(draft.validate().isValid, isTrue);
  });

  test('draft rejects empty and whitespace-only collection point IDs', () {
    for (final id in ['', '  ']) {
      final draft = SubmissionDraft(
        items: [SubmissionItem(wasteTypeId: '1', estimatedWeightKg: 1)],
        collectionPoint: CollectionPoint(id: id, name: 'Titik tidak valid'),
        incentivePreference: IncentivePreference.wallet,
      );

      expect(
        draft.validate().errors,
        contains('Titik pengumpulan belum valid.'),
        reason: 'collection point ID: "$id"',
      );
    }
  });

  test('draft rejects a whitespace-only waste type identifier', () {
    final draft = SubmissionDraft(
      items: [const SubmissionItem(wasteTypeId: '  ', estimatedWeightKg: 1)],
      collectionPoint: point,
      incentivePreference: IncentivePreference.wallet,
    );

    expect(draft.validate().errors, contains('Jenis sampah belum valid.'));
  });

  test('draft validates a prepopulated pending edit submission', () {
    final submission = Submission.fromJson({
      'id': '21',
      'status': 'pending',
      'incentive_preference': 'donation',
      'collection_point': {'id': '10', 'name': 'Titik Fakultas'},
      'items': [
        {
          'waste_type': {'id': '1', 'name': 'Plastik', 'price_per_kg': 3000},
          'estimated_weight': '1.25',
        },
      ],
    });
    final draft = SubmissionDraft(
      items: submission.items,
      collectionPoint: submission.collectionPoint,
      incentivePreference: submission.incentivePreference,
    );

    expect(submission.canBeEdited, isTrue);
    expect(draft.validate().isValid, isTrue);
    expect(draft.items.single.estimatedWeightKg, 1.25);
    expect(draft.incentivePreference, IncentivePreference.donation);
  });

  test('draft serializes wallet and donation preferences using API values', () {
    SubmissionDraft draftFor(IncentivePreference preference) => SubmissionDraft(
      items: const [SubmissionItem(wasteTypeId: '1', estimatedWeightKg: 1)],
      collectionPoint: point,
      incentivePreference: preference,
    );

    expect(
      draftFor(IncentivePreference.wallet).toJson()['incentive_preference'],
      'wallet',
    );
    expect(
      draftFor(IncentivePreference.donation).toJson()['incentive_preference'],
      'donation',
    );
  });

  test('draft calculates decimal totals and incentives across waste types', () {
    final draft = SubmissionDraft(
      items: [
        SubmissionItem(
          wasteTypeId: '1',
          wasteType: const WasteType(
            id: '1',
            name: 'Plastik',
            pricePerKg: 2000,
          ),
          estimatedWeightKg: 1.25,
        ),
        SubmissionItem(
          wasteTypeId: '2',
          wasteType: const WasteType(id: '2', name: 'Logam', pricePerKg: 6000),
          estimatedWeightKg: 0.5,
        ),
      ],
      collectionPoint: point,
      incentivePreference: IncentivePreference.wallet,
    );

    expect(draft.estimatedTotalWeightKg, closeTo(1.75, 1e-12));
    expect(draft.estimatedIncentiveValue, closeTo(5500, 1e-8));
  });

  test('estimated totals recalculate after changing and removing items', () {
    final items = <SubmissionItem>[
      const SubmissionItem(
        wasteTypeId: '1',
        wasteType: WasteType(id: '1', name: 'A', pricePerKg: 100),
        estimatedWeightKg: 0.1,
      ),
      const SubmissionItem(
        wasteTypeId: '2',
        wasteType: WasteType(id: '2', name: 'B', pricePerKg: 100),
        estimatedWeightKg: 0.2,
      ),
    ];
    final draft = SubmissionDraft(
      items: items,
      collectionPoint: point,
      incentivePreference: IncentivePreference.wallet,
    );

    expect(draft.estimatedTotalWeightKg, closeTo(0.3, 1e-12));
    expect(draft.estimatedIncentiveValue, closeTo(30, 1e-10));
    items[0] = const SubmissionItem(
      wasteTypeId: '1',
      wasteType: WasteType(id: '1', name: 'A', pricePerKg: 100),
      estimatedWeightKg: 0.4,
    );
    expect(draft.estimatedTotalWeightKg, closeTo(0.6, 1e-12));
    expect(draft.estimatedIncentiveValue, closeTo(60, 1e-10));
    items.removeLast();
    expect(draft.estimatedTotalWeightKg, closeTo(0.4, 1e-12));
    expect(draft.estimatedIncentiveValue, closeTo(40, 1e-10));
  });

  test(
    'missing incentive rate stays unknown while an explicit zero is valid',
    () {
      final unpricedType = WasteType.fromJson({'id': '2', 'name': 'Kaca'});
      final zeroRateType = WasteType.fromJson({
        'id': '3',
        'name': 'Kertas',
        'price_per_kg': '0',
      });

      expect(unpricedType.pricePerKg, isNull);
      expect(zeroRateType.pricePerKg, 0);
      expect(
        SubmissionItem(
          wasteTypeId: zeroRateType.id,
          wasteType: zeroRateType,
          estimatedWeightKg: 2,
        ).estimatedValue,
        0,
      );
    },
  );

  test(
    'waste type and collection point serialize supported optional fields',
    () {
      final type = WasteType.fromJson({
        'id': 5,
        'name': 'Kardus',
        'category': 'Kertas',
        'description': 'Kardus bersih',
        'price_per_kg': '1500.5',
      });
      final location = CollectionPoint.fromJson({
        'id': 10,
        'name': 'Titik Fakultas',
        'address': 'Depok',
        'latitude': '-6.2',
        'longitude': '106.8',
        'operating_hours': '08:00-17:00',
      });

      expect(type.toJson(), {
        'id': '5',
        'name': 'Kardus',
        'category': 'Kertas',
        'description': 'Kardus bersih',
        'price_per_kg': 1500.5,
      });
      expect(location.toJson(), {
        'id': '10',
        'name': 'Titik Fakultas',
        'address': 'Depok',
        'latitude': -6.2,
        'longitude': 106.8,
        'operating_hours': '08:00-17:00',
      });
      expect(WasteType.fromJson(type.toJson()).toJson(), type.toJson());
      expect(
        CollectionPoint.fromJson(location.toJson()).toJson(),
        location.toJson(),
      );

      final minimalType = WasteType.fromJson({'id': '6', 'name': 'Kaca'});
      final minimalLocation = CollectionPoint.fromJson({
        'id': '11',
        'name': 'Titik Kota',
      });
      expect(minimalType.pricePerKg, isNull);
      expect(minimalType.category, isNull);
      expect(minimalLocation.address, isNull);
      expect(minimalLocation.latitude, isNull);
      expect(minimalLocation.longitude, isNull);
      expect(minimalLocation.operatingHours, isNull);
    },
  );

  test('optional and null submission fields remain absent', () {
    final submission = Submission.fromJson({
      'id': '22',
      'status': 'verified',
      'collection_point': null,
      'items': [
        {
          'waste_type': {'id': '1', 'name': 'Plastik', 'price_per_kg': null},
          'estimated_weight': '2.5',
          'actual_weight': null,
          'actual_incentive': null,
        },
      ],
      'total_actual_weight': null,
      'final_incentive': null,
    });

    expect(submission.collectionPoint, isNull);
    expect(submission.items.single.wasteType?.pricePerKg, isNull);
    expect(submission.items.single.actualWeightKg, isNull);
    expect(submission.items.single.reportedActualIncentive, isNull);
    expect(submission.reportedActualWeightKg, isNull);
    expect(submission.finalIncentiveAmount, isNull);
    expect(submission.hasActualWeight, isFalse);
  });

  test('partial item weighing does not imply a complete actual total', () {
    final submission = Submission.fromJson({
      'id': '23',
      'status': 'verified',
      'items': [
        {
          'waste_type': {'id': '1', 'name': 'Plastik'},
          'estimated_weight': 2,
          'actual_weight': 1.5,
        },
        {
          'waste_type': {'id': '2', 'name': 'Logam'},
          'estimated_weight': 1,
        },
      ],
    });

    expect(submission.items.first.actualWeightKg, 1.5);
    expect(submission.items.last.actualWeightKg, isNull);
    expect(submission.hasActualWeight, isFalse);
  });

  test('empty item collection and missing required IDs are handled safely', () {
    final emptySubmission = Submission.fromJson({
      'id': '24',
      'status': 'pending',
      'items': [],
    });
    final malformedItem = SubmissionItem.fromJson({'estimated_weight': null});
    final draft = SubmissionDraft(
      items: [malformedItem],
      collectionPoint: point,
      incentivePreference: IncentivePreference.wallet,
    );

    expect(emptySubmission.items, isEmpty);
    expect(emptySubmission.collectionPoint, isNull);
    expect(emptySubmission.incentivePreference, IncentivePreference.wallet);
    expect(emptySubmission.createdAt, isNull);
    expect(emptySubmission.updatedAt, isNull);
    expect(malformedItem.wasteTypeId, isEmpty);
    expect(draft.validate().isValid, isFalse);
    expect(draft.validate().errors, contains('Jenis sampah belum valid.'));
    expect(
      draft.validate().errors,
      contains('Berat perkiraan harus lebih dari nol.'),
    );
  });

  test('submission maps status and actual weighing results', () {
    final submission = Submission.fromJson({
      'id': 42,
      'status': 'verified',
      'incentive_preference': 'donation',
      'collection_point': {'id': 10, 'name': 'Titik Fakultas'},
      'items': [
        {
          'waste_type': {'id': 1, 'name': 'Plastik', 'price_per_kg': 3000},
          'estimated_weight': '4',
          'actual_weight': '3.5',
        },
      ],
    });

    expect(submission.id, '42');
    expect(submission.status, SubmissionStatus.verified);
    expect(submission.incentivePreference, IncentivePreference.donation);
    expect(submission.estimatedWeightKg, 4);
    expect(submission.actualWeightKg, 3.5);
    expect(submission.hasActualWeight, isTrue);
    expect(submission.canBeEdited, isFalse);
  });

  test('only pending submissions can be edited or canceled', () {
    const pending = Submission(
      id: '1',
      status: SubmissionStatus.pending,
      incentivePreference: IncentivePreference.wallet,
      items: [],
    );
    const canceled = Submission(
      id: '2',
      status: SubmissionStatus.canceled,
      incentivePreference: IncentivePreference.wallet,
      items: [],
    );
    const verified = Submission(
      id: '3',
      status: SubmissionStatus.verified,
      incentivePreference: IncentivePreference.wallet,
      items: [],
    );

    expect(pending.canBeEdited, isTrue);
    expect(pending.canBeCanceled, isTrue);
    expect(canceled.canBeEdited, isFalse);
    expect(canceled.canBeCanceled, isFalse);
    expect(verified.canBeEdited, isFalse);
    expect(verified.canBeCanceled, isFalse);
  });

  test('unknown submission status never enables pending actions', () {
    final submission = Submission.fromJson({
      'id': 7,
      'status': 'awaiting_review',
      'items': [],
    });

    expect(submission.status, SubmissionStatus.unknown);
    expect(submission.canBeEdited, isFalse);
    expect(submission.canBeCanceled, isFalse);
  });

  test('status parsing normalizes supported values and unknown fallbacks', () {
    expect(SubmissionStatus.parse(' PENDING '), SubmissionStatus.pending);
    expect(SubmissionStatus.parse('verified'), SubmissionStatus.verified);
    expect(SubmissionStatus.parse('canceled'), SubmissionStatus.canceled);
    expect(SubmissionStatus.parse('cancelled'), SubmissionStatus.canceled);
    expect(SubmissionStatus.parse('future_status'), SubmissionStatus.unknown);
    expect(SubmissionStatus.parse(null), SubmissionStatus.unknown);
  });

  test('maps authoritative submission totals when supplied', () {
    final submission = Submission.fromJson({
      'id': 8,
      'status': 'verified',
      'total_estimated_weight': '7.5',
      'total_actual_weight': '6.25',
      'estimated_incentive_total': '12000',
      'final_incentive': '10500',
      'items': [
        {
          'waste_type': {'id': 1, 'name': 'Plastik', 'price_per_kg': 3000},
          'estimated_weight': 2,
          'actual_weight': 1.5,
        },
      ],
    });

    expect(submission.estimatedWeightKg, 7.5);
    expect(submission.actualWeightKg, 6.25);
    expect(submission.estimatedIncentiveAmount, 12000);
    expect(submission.finalIncentiveAmount, 10500);
    expect(submission.hasActualWeight, isTrue);
  });
}
