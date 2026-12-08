import 'collection_point.dart';
import 'incentive_preference.dart';
import 'submission_item.dart';
import 'submission_status.dart';

class Submission {
  const Submission({
    required this.id,
    required this.status,
    required this.incentivePreference,
    required this.items,
    this.collectionPoint,
    this.collectionPointId,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final SubmissionStatus status;
  final IncentivePreference incentivePreference;
  final CollectionPoint? collectionPoint;
  final String? collectionPointId;
  final List<SubmissionItem> items;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  double get estimatedWeightKg =>
      items.fold(0, (total, item) => total + item.estimatedWeightKg);

  double get actualWeightKg =>
      items.fold(0, (total, item) => total + (item.actualWeightKg ?? 0));

  bool get hasActualWeight =>
      status == SubmissionStatus.verified &&
      items.any((item) => item.actualWeightKg != null);

  double get estimatedIncentiveValue =>
      items.fold(0, (total, item) => total + item.estimatedValue);

  double get actualIncentiveValue =>
      items.fold(0, (total, item) => total + item.actualValue);

  bool get canBeEdited => status.isPending;
  bool get canBeCanceled => status.isPending;

  factory Submission.fromJson(Map<String, dynamic> json) {
    final rawItems =
        json['items'] ?? json['submission_items'] ?? json['waste_items'];
    final items = <SubmissionItem>[];
    if (rawItems is List) {
      for (final rawItem in rawItems) {
        if (rawItem is Map) {
          items.add(
            SubmissionItem.fromJson(Map<String, dynamic>.from(rawItem)),
          );
        }
      }
    }

    final nestedPoint =
        json['collection_point'] ?? json['dropoff_point'] ?? json['location'];
    CollectionPoint? collectionPoint;
    String? collectionPointId;
    if (nestedPoint is Map<String, dynamic>) {
      collectionPoint = CollectionPoint.fromJson(nestedPoint);
      collectionPointId = collectionPoint.id;
    } else if (nestedPoint != null) {
      collectionPointId = nestedPoint.toString();
    }
    collectionPointId = (json['collection_point_id'] ?? collectionPointId)
        ?.toString();

    final rawStatus = json['status'] ?? json['submission_status'];
    final rawPreference =
        json['incentive_preference'] ??
        json['incentive_option'] ??
        json['allocation'] ??
        json['insentif'];

    return Submission(
      id: (json['id'] ?? json['pk'] ?? '').toString(),
      status: SubmissionStatus.parse(rawStatus),
      incentivePreference: IncentivePreference.parse(rawPreference),
      collectionPoint:
          collectionPoint ??
          ((json['collection_point_detail'] is Map<String, dynamic>)
              ? CollectionPoint.fromJson(
                  json['collection_point_detail'] as Map<String, dynamic>,
                )
              : null),
      collectionPointId: collectionPointId,
      items: items,
      createdAt: _toDateTime(json['created_at'] ?? json['created']),
      updatedAt: _toDateTime(json['updated_at'] ?? json['updated']),
    );
  }
}

DateTime? _toDateTime(Object? value) {
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value);
  }
  return null;
}
