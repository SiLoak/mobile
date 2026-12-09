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
    this.reportedEstimatedWeightKg,
    this.reportedActualWeightKg,
    this.estimatedIncentiveAmount,
    this.finalIncentiveAmount,
  });

  final String id;
  final SubmissionStatus status;
  final IncentivePreference incentivePreference;
  final CollectionPoint? collectionPoint;
  final String? collectionPointId;
  final List<SubmissionItem> items;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final double? reportedEstimatedWeightKg;
  final double? reportedActualWeightKg;
  final double? estimatedIncentiveAmount;
  final double? finalIncentiveAmount;

  double get estimatedWeightKg =>
      reportedEstimatedWeightKg ??
      items.fold(0, (total, item) => total + item.estimatedWeightKg);

  double get actualWeightKg =>
      reportedActualWeightKg ??
      items.fold(0, (total, item) => total + (item.actualWeightKg ?? 0));

  bool get hasActualWeight =>
      status == SubmissionStatus.verified &&
      (reportedActualWeightKg != null ||
          (items.isNotEmpty &&
              items.every((item) => item.actualWeightKg != null)));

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
        json['incentive_allocation'] ??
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
      reportedEstimatedWeightKg: _toDouble(
        json['estimated_weight'] ??
            json['total_estimated_weight'] ??
            json['estimated_total_weight'] ??
            json['estimated_weight_total'],
      ),
      reportedActualWeightKg: _toDouble(
        json['actual_weight'] ??
            json['total_actual_weight'] ??
            json['actual_total_weight'] ??
            json['actual_weight_total'],
      ),
      estimatedIncentiveAmount: _toDouble(
        json['estimated_reward'] ??
            json['estimated_incentive_total'] ??
            json['estimated_incentive'] ??
            json['incentive_estimate'],
      ),
      finalIncentiveAmount: _toDouble(
        json['actual_reward'] ??
            json['final_incentive'] ??
            json['final_incentive_amount'] ??
            json['actual_incentive'] ??
            json['incentive_amount'],
      ),
    );
  }
}

DateTime? _toDateTime(Object? value) {
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value);
  }
  return null;
}

double? _toDouble(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}
