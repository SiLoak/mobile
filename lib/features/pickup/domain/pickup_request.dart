import 'package:json_annotation/json_annotation.dart';

part 'pickup_request.g.dart';

double? decimalFromJson(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

@JsonSerializable(fieldRename: FieldRename.snake)
class PickupRequest {
  const PickupRequest({
    required this.id,
    required this.status,
    required this.scheduledDate,
    required this.timeSlot,
    this.statusDisplay = '',
    this.timeSlotDisplay = '',
    this.pickupAddress = '',
    this.addressDetail = '',
    this.giverName,
    this.itemNames = const [],
    this.estimatedWeight,
    this.actualWeight,
    this.estimatedReward,
    this.actualReward,
    this.createdAt,
    this.completedAt,
    this.verifiedAt,
  });

  factory PickupRequest.fromJson(Map<String, dynamic> json) =>
    _$PickupRequestFromJson(json);

  final String id;

  final String status;
  
  final DateTime scheduledDate;
  
  final String timeSlot;

  @JsonKey(defaultValue: '')
  final String statusDisplay;

  @JsonKey(defaultValue: '')
  final String timeSlotDisplay;

  @JsonKey(defaultValue: '')
  final String pickupAddress;

  @JsonKey(defaultValue: '')
  final String addressDetail;

  final String? giverName;

  @JsonKey(defaultValue: <String>[])
  final List<String> itemNames;

  @JsonKey(fromJson: decimalFromJson)
  final double? estimatedWeight;

  @JsonKey(fromJson: decimalFromJson)
  final double? actualWeight;

  @JsonKey(fromJson: decimalFromJson)
  final double? estimatedReward;

  @JsonKey(fromJson: decimalFromJson)
  final double? actualReward;

  final DateTime? createdAt;

  final DateTime? completedAt;

  final DateTime? verifiedAt;

  Map<String, dynamic> toJson() => _$PickupRequestToJson(this);
}