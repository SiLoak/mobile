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
    'draft accepts one collection point and up to six unique waste types',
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

    expect(pending.canBeEdited, isTrue);
    expect(pending.canBeCanceled, isTrue);
    expect(canceled.canBeEdited, isFalse);
    expect(canceled.canBeCanceled, isFalse);
  });
}
