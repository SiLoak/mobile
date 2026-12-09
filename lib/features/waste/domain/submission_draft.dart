import 'collection_point.dart';
import 'incentive_preference.dart';
import 'submission_item.dart';

class SubmissionDraft {
  const SubmissionDraft({
    required this.items,
    required this.collectionPoint,
    required this.incentivePreference,
  });

  final List<SubmissionItem> items;
  final CollectionPoint? collectionPoint;
  final IncentivePreference incentivePreference;

  double get estimatedTotalWeightKg =>
      items.fold(0, (total, item) => total + item.estimatedWeightKg);

  double get estimatedIncentiveValue =>
      items.fold(0, (total, item) => total + item.estimatedValue);

  SubmissionValidationResult validate() {
    final errors = <String>[];
    final point = collectionPoint;

    if (point == null) {
      errors.add('Pilih satu titik pengumpulan.');
    } else if (point.id.trim().isEmpty) {
      errors.add('Titik pengumpulan belum valid.');
    }
    if (items.isEmpty) {
      errors.add('Tambahkan minimal satu jenis sampah.');
    }

    final uniqueTypeIds = <String>{};
    for (final item in items) {
      if (item.wasteTypeId.trim().isEmpty) {
        errors.add('Jenis sampah belum valid.');
      } else {
        uniqueTypeIds.add(item.wasteTypeId);
      }
      if (!item.estimatedWeightKg.isFinite) {
        errors.add('Berat perkiraan harus berupa angka yang valid.');
      } else if (item.estimatedWeightKg <= 0) {
        errors.add('Berat perkiraan harus lebih dari nol.');
      }
    }

    if (uniqueTypeIds.length > 6) {
      errors.add('Maksimal enam jenis sampah unik per pengajuan.');
    }
    if (items.length > uniqueTypeIds.length) {
      errors.add('Jenis sampah tidak boleh dipilih lebih dari satu kali.');
    }

    return SubmissionValidationResult(errors);
  }

  Map<String, dynamic> toJson() => {
    'items': items.map((item) => item.toJson()).toList(),
    'collection_point': collectionPoint?.id,
    'incentive_preference': incentivePreference.apiValue,
  };
}

class SubmissionValidationResult {
  const SubmissionValidationResult(this.errors);

  final List<String> errors;

  bool get isValid => errors.isEmpty;
}
