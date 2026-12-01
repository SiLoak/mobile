import 'package:json_annotation/json_annotation.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_request.dart'
  show decimalFromJson;

part 'pickup_detail.g.dart';

@JsonSerializable(fieldRename: FieldRename.snake)
class PickupLineItem {
  const PickupLineItem({
    required this.id,
    required this.wasteTypeName,
    this.wasteTypeCategory = '',
    this.estimatedWeight,
    this.actualWeight,
    this.unitRateSnapshot,
  });

  factory PickupLineItem.fromJson(Map<String, dynamic> json) =>
    _$PickupLineItemFromJson(json);

  final int id;

  final String wasteTypeName;

  @JsonKey(defaultValue: '')
  final String wasteTypeCategory;

  @JsonKey(fromJson: decimalFromJson)
  final double? estimatedWeight;

  @JsonKey(fromJson: decimalFromJson)
  final double? actualWeight;

  @JsonKey(fromJson: decimalFromJson)
  final double? unitRateSnapshot;

  Map<String, dynamic> toJson() => _$PickupLineItemToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class PickupStatusEntry {
  const PickupStatusEntry({
    required this.newStatus,
    required this.newStatusDisplay,
    required this.createdAt,
    this.previousStatus = '',
    this.changedByName,
    this.note = '',
  });

  factory PickupStatusEntry.fromJson(Map<String, dynamic> json) =>
    _$PickupStatusEntryFromJson(json);

  @JsonKey(defaultValue: '')
  final String previousStatus;

  final String newStatus;
  final String newStatusDisplay;

  final String? changedByName;

  @JsonKey(defaultValue: '')
  final String note;

  final DateTime createdAt;

  Map<String, dynamic> toJson() => _$PickupStatusEntryToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class PickupAction {
  const PickupAction({
    required this.status,
    required this.label,
    this.danger = false,
    this.needsNote = false,
  });

  factory PickupAction.fromJson(Map<String, dynamic> json) =>
      _$PickupActionFromJson(json);

  final String status;
  final String label;

  @JsonKey(defaultValue: false)
  final bool danger;

  @JsonKey(defaultValue: false)
  final bool needsNote;

  Map<String, dynamic> toJson() => _$PickupActionToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class PickupDetail {
  const PickupDetail({
    required this.id,
    required this.status,
    required this.statusDisplay,
    required this.scheduledDate,
    required this.createdAt,
    this.timeSlotDisplay = '',
    this.statusMessage = '',
    this.statusReason = '',
    this.pickupAddress = '',
    this.addressDetail = '',
    this.latitude,
    this.longitude,
    this.contactPhone,
    this.giverName,
    this.collectorName,
    this.incentiveAllocation = '',
    this.incentiveAllocationDisplay = '',
    this.items = const [],
    this.statusHistory = const [],
    this.estimatedWeight,
    this.actualWeight,
    this.estimatedReward,
    this.actualReward,
    this.completedAt,
    this.cancelledAt,
    this.verifiedAt,
    this.isOwner = false,
    this.isAssigned = false,
    this.canAccept = false,
    this.canSeeContact = false,
    this.canWeigh = false,
    this.isCancellable = false,
    this.payoutPending = false,
    this.actions = const [],
  });

  factory PickupDetail.fromJson(Map<String, dynamic> json) =>
      _$PickupDetailFromJson(json);

  final String id;

  final String status;
  final String statusDisplay;

  @JsonKey(defaultValue: '')
  final String statusMessage;

  @JsonKey(defaultValue: '')
  final String statusReason;

  final DateTime scheduledDate;

  @JsonKey(defaultValue: '')
  final String timeSlotDisplay;

  @JsonKey(defaultValue: '')
  final String pickupAddress;

  @JsonKey(defaultValue: '')
  final String addressDetail;

  @JsonKey(fromJson: decimalFromJson)
  final double? latitude;

  @JsonKey(fromJson: decimalFromJson)
  final double? longitude;

  final String? contactPhone;

  final String? giverName;
  final String? collectorName;

  @JsonKey(defaultValue: '')
  final String incentiveAllocation;

  @JsonKey(defaultValue: '')
  final String incentiveAllocationDisplay;

  @JsonKey(defaultValue: <PickupLineItem>[])
  final List<PickupLineItem> items;

  @JsonKey(defaultValue: <PickupStatusEntry>[])
  final List<PickupStatusEntry> statusHistory;

  @JsonKey(fromJson: decimalFromJson)
  final double? estimatedWeight;

  @JsonKey(fromJson: decimalFromJson)
  final double? actualWeight;

  @JsonKey(fromJson: decimalFromJson)
  final double? estimatedReward;

  @JsonKey(fromJson: decimalFromJson)
  final double? actualReward;

  final DateTime createdAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;

  final DateTime? verifiedAt;

  @JsonKey(defaultValue: false)
  final bool isOwner;

  @JsonKey(defaultValue: false)
  final bool isAssigned;

  @JsonKey(defaultValue: false)
  final bool canAccept;

  @JsonKey(defaultValue: false)
  final bool canSeeContact;

  @JsonKey(defaultValue: false)
  final bool canWeigh;

  @JsonKey(defaultValue: false)
  final bool isCancellable;

  @JsonKey(defaultValue: false)
  final bool payoutPending;

  @JsonKey(defaultValue: <PickupAction>[])
  final List<PickupAction> actions;

  Map<String, dynamic> toJson() => _$PickupDetailToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class PickupChoice {
  const PickupChoice({required this.value, required this.label});

  factory PickupChoice.fromJson(Map<String, dynamic> json) =>
      _$PickupChoiceFromJson(json);

  final String value;

  final String label;

  Map<String, dynamic> toJson() => _$PickupChoiceToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class WasteTypeOption {
  const WasteTypeOption({
    required this.id,
    required this.name,
    this.category = '',
    this.ratePerKg,
  });

  factory WasteTypeOption.fromJson(Map<String, dynamic> json) =>
      _$WasteTypeOptionFromJson(json);

  final int id;
  final String name;

  @JsonKey(defaultValue: '')
  final String category;

  @JsonKey(fromJson: decimalFromJson)
  final double? ratePerKg;

  Map<String, dynamic> toJson() => _$WasteTypeOptionToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class PickupOptions {
  const PickupOptions({
    this.maxDaysAhead = 30,
    this.timeSlots = const [],
    this.incentiveAllocations = const [],
    this.wasteTypes = const [],
  });

  factory PickupOptions.fromJson(Map<String, dynamic> json) =>
      _$PickupOptionsFromJson(json);

  @JsonKey(defaultValue: 30)
  final int maxDaysAhead;

  @JsonKey(defaultValue: <PickupChoice>[])
  final List<PickupChoice> timeSlots;

  @JsonKey(defaultValue: <PickupChoice>[])
  final List<PickupChoice> incentiveAllocations;

  @JsonKey(defaultValue: <WasteTypeOption>[])
  final List<WasteTypeOption> wasteTypes;

  Map<String, dynamic> toJson() => _$PickupOptionsToJson(this);
}