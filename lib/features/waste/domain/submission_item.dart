import 'waste_type.dart';

class SubmissionItem {
  const SubmissionItem({
    required this.wasteTypeId,
    required this.estimatedWeightKg,
    this.wasteType,
    this.actualWeightKg,
    this.reportedEstimatedIncentive,
    this.reportedActualIncentive,
  });

  final String wasteTypeId;
  final WasteType? wasteType;
  final double estimatedWeightKg;
  final double? actualWeightKg;
  final double? reportedEstimatedIncentive;
  final double? reportedActualIncentive;

  double get estimatedValue => estimatedWeightKg * (wasteType?.pricePerKg ?? 0);

  double get actualValue =>
      (actualWeightKg ?? 0) * (wasteType?.pricePerKg ?? 0);

  factory SubmissionItem.fromJson(Map<String, dynamic> json) {
    final nested = json['waste_type'] ?? json['jenis_sampah'];
    String wasteTypeId = '';
    WasteType? wasteType;

    if (nested is Map<String, dynamic>) {
      wasteType = WasteType.fromJson(nested);
      wasteTypeId = wasteType.id;
    } else if (nested != null) {
      wasteTypeId = nested.toString();
    }

    wasteTypeId = (json['waste_type_id'] ?? wasteTypeId).toString();

    return SubmissionItem(
      wasteTypeId: wasteTypeId,
      wasteType:
          wasteType ??
          ((json['waste_type_detail'] is Map<String, dynamic>)
              ? WasteType.fromJson(
                  json['waste_type_detail'] as Map<String, dynamic>,
                )
              : null),
      estimatedWeightKg:
          _toDouble(
            json['estimated_weight'] ??
                json['estimated_weight_kg'] ??
                json['weight'] ??
                json['perkiraan_berat'],
          ) ??
          0,
      actualWeightKg: _toDouble(
        json['actual_weight'] ??
            json['actual_weight_kg'] ??
            json['berat_aktual'],
      ),
      reportedEstimatedIncentive: _toDouble(
        json['estimated_subtotal'] ??
            json['estimated_incentive'] ??
            json['estimated_incentive_amount'] ??
            json['incentive_estimate'],
      ),
      reportedActualIncentive: _toDouble(
        json['actual_subtotal'] ??
            json['actual_incentive'] ??
            json['final_incentive'] ??
            json['incentive_amount'],
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'waste_type': wasteTypeId,
    'estimated_weight': estimatedWeightKg,
  };
}

double? _toDouble(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}
