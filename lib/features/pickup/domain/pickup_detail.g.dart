// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pickup_detail.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PickupLineItem _$PickupLineItemFromJson(Map<String, dynamic> json) =>
    PickupLineItem(
      id: (json['id'] as num).toInt(),
      wasteTypeName: json['waste_type_name'] as String,
      wasteTypeCategory: json['waste_type_category'] as String? ?? '',
      estimatedWeight: decimalFromJson(json['estimated_weight']),
      actualWeight: decimalFromJson(json['actual_weight']),
      unitRateSnapshot: decimalFromJson(json['unit_rate_snapshot']),
    );

Map<String, dynamic> _$PickupLineItemToJson(PickupLineItem instance) =>
    <String, dynamic>{
      'id': instance.id,
      'waste_type_name': instance.wasteTypeName,
      'waste_type_category': instance.wasteTypeCategory,
      'estimated_weight': instance.estimatedWeight,
      'actual_weight': instance.actualWeight,
      'unit_rate_snapshot': instance.unitRateSnapshot,
    };

PickupStatusEntry _$PickupStatusEntryFromJson(Map<String, dynamic> json) =>
    PickupStatusEntry(
      newStatus: json['new_status'] as String,
      newStatusDisplay: json['new_status_display'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      previousStatus: json['previous_status'] as String? ?? '',
      changedByName: json['changed_by_name'] as String?,
      note: json['note'] as String? ?? '',
    );

Map<String, dynamic> _$PickupStatusEntryToJson(PickupStatusEntry instance) =>
    <String, dynamic>{
      'previous_status': instance.previousStatus,
      'new_status': instance.newStatus,
      'new_status_display': instance.newStatusDisplay,
      'changed_by_name': instance.changedByName,
      'note': instance.note,
      'created_at': instance.createdAt.toIso8601String(),
    };

PickupAction _$PickupActionFromJson(Map<String, dynamic> json) => PickupAction(
  status: json['status'] as String,
  label: json['label'] as String,
  danger: json['danger'] as bool? ?? false,
  needsNote: json['needs_note'] as bool? ?? false,
);

Map<String, dynamic> _$PickupActionToJson(PickupAction instance) =>
    <String, dynamic>{
      'status': instance.status,
      'label': instance.label,
      'danger': instance.danger,
      'needs_note': instance.needsNote,
    };

PickupDetail _$PickupDetailFromJson(Map<String, dynamic> json) => PickupDetail(
  id: json['id'] as String,
  status: json['status'] as String,
  statusDisplay: json['status_display'] as String,
  scheduledDate: DateTime.parse(json['scheduled_date'] as String),
  createdAt: DateTime.parse(json['created_at'] as String),
  timeSlotDisplay: json['time_slot_display'] as String? ?? '',
  statusMessage: json['status_message'] as String? ?? '',
  statusReason: json['status_reason'] as String? ?? '',
  pickupAddress: json['pickup_address'] as String? ?? '',
  addressDetail: json['address_detail'] as String? ?? '',
  latitude: decimalFromJson(json['latitude']),
  longitude: decimalFromJson(json['longitude']),
  contactPhone: json['contact_phone'] as String?,
  giverName: json['giver_name'] as String?,
  collectorName: json['collector_name'] as String?,
  incentiveAllocation: json['incentive_allocation'] as String? ?? '',
  incentiveAllocationDisplay:
      json['incentive_allocation_display'] as String? ?? '',
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => PickupLineItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  statusHistory:
      (json['status_history'] as List<dynamic>?)
          ?.map((e) => PickupStatusEntry.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  estimatedWeight: decimalFromJson(json['estimated_weight']),
  actualWeight: decimalFromJson(json['actual_weight']),
  estimatedReward: decimalFromJson(json['estimated_reward']),
  actualReward: decimalFromJson(json['actual_reward']),
  completedAt: json['completed_at'] == null
      ? null
      : DateTime.parse(json['completed_at'] as String),
  cancelledAt: json['cancelled_at'] == null
      ? null
      : DateTime.parse(json['cancelled_at'] as String),
  verifiedAt: json['verified_at'] == null
      ? null
      : DateTime.parse(json['verified_at'] as String),
  isOwner: json['is_owner'] as bool? ?? false,
  isAssigned: json['is_assigned'] as bool? ?? false,
  canAccept: json['can_accept'] as bool? ?? false,
  canSeeContact: json['can_see_contact'] as bool? ?? false,
  canWeigh: json['can_weigh'] as bool? ?? false,
  isCancellable: json['is_cancellable'] as bool? ?? false,
  payoutPending: json['payout_pending'] as bool? ?? false,
  actions:
      (json['actions'] as List<dynamic>?)
          ?.map((e) => PickupAction.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$PickupDetailToJson(PickupDetail instance) =>
    <String, dynamic>{
      'id': instance.id,
      'status': instance.status,
      'status_display': instance.statusDisplay,
      'status_message': instance.statusMessage,
      'status_reason': instance.statusReason,
      'scheduled_date': instance.scheduledDate.toIso8601String(),
      'time_slot_display': instance.timeSlotDisplay,
      'pickup_address': instance.pickupAddress,
      'address_detail': instance.addressDetail,
      'latitude': instance.latitude,
      'longitude': instance.longitude,
      'contact_phone': instance.contactPhone,
      'giver_name': instance.giverName,
      'collector_name': instance.collectorName,
      'incentive_allocation': instance.incentiveAllocation,
      'incentive_allocation_display': instance.incentiveAllocationDisplay,
      'items': instance.items,
      'status_history': instance.statusHistory,
      'estimated_weight': instance.estimatedWeight,
      'actual_weight': instance.actualWeight,
      'estimated_reward': instance.estimatedReward,
      'actual_reward': instance.actualReward,
      'created_at': instance.createdAt.toIso8601String(),
      'completed_at': instance.completedAt?.toIso8601String(),
      'cancelled_at': instance.cancelledAt?.toIso8601String(),
      'verified_at': instance.verifiedAt?.toIso8601String(),
      'is_owner': instance.isOwner,
      'is_assigned': instance.isAssigned,
      'can_accept': instance.canAccept,
      'can_see_contact': instance.canSeeContact,
      'can_weigh': instance.canWeigh,
      'is_cancellable': instance.isCancellable,
      'payout_pending': instance.payoutPending,
      'actions': instance.actions,
    };

PickupChoice _$PickupChoiceFromJson(Map<String, dynamic> json) => PickupChoice(
  value: json['value'] as String,
  label: json['label'] as String,
);

Map<String, dynamic> _$PickupChoiceToJson(PickupChoice instance) =>
    <String, dynamic>{'value': instance.value, 'label': instance.label};

WasteTypeOption _$WasteTypeOptionFromJson(Map<String, dynamic> json) =>
    WasteTypeOption(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      category: json['category'] as String? ?? '',
      ratePerKg: decimalFromJson(json['rate_per_kg']),
    );

Map<String, dynamic> _$WasteTypeOptionToJson(WasteTypeOption instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'category': instance.category,
      'rate_per_kg': instance.ratePerKg,
    };

PickupOptions _$PickupOptionsFromJson(Map<String, dynamic> json) =>
    PickupOptions(
      maxDaysAhead: (json['max_days_ahead'] as num?)?.toInt() ?? 30,
      timeSlots:
          (json['time_slots'] as List<dynamic>?)
              ?.map((e) => PickupChoice.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      incentiveAllocations:
          (json['incentive_allocations'] as List<dynamic>?)
              ?.map((e) => PickupChoice.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      wasteTypes:
          (json['waste_types'] as List<dynamic>?)
              ?.map((e) => WasteTypeOption.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );

Map<String, dynamic> _$PickupOptionsToJson(PickupOptions instance) =>
    <String, dynamic>{
      'max_days_ahead': instance.maxDaysAhead,
      'time_slots': instance.timeSlots,
      'incentive_allocations': instance.incentiveAllocations,
      'waste_types': instance.wasteTypes,
    };
