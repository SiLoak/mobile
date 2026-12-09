// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pickup_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PickupRequest _$PickupRequestFromJson(Map<String, dynamic> json) =>
    PickupRequest(
      id: json['id'] as String,
      status: json['status'] as String,
      scheduledDate: DateTime.parse(json['scheduled_date'] as String),
      timeSlot: json['time_slot'] as String,
      statusDisplay: json['status_display'] as String? ?? '',
      timeSlotDisplay: json['time_slot_display'] as String? ?? '',
      pickupAddress: json['pickup_address'] as String? ?? '',
      addressDetail: json['address_detail'] as String? ?? '',
      giverName: json['giver_name'] as String?,
      itemNames:
          (json['item_names'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      estimatedWeight: decimalFromJson(json['estimated_weight']),
      actualWeight: decimalFromJson(json['actual_weight']),
      estimatedReward: decimalFromJson(json['estimated_reward']),
      actualReward: decimalFromJson(json['actual_reward']),
      createdAt: json['created_at'] == null
          ? null
          : DateTime.parse(json['created_at'] as String),
      completedAt: json['completed_at'] == null
          ? null
          : DateTime.parse(json['completed_at'] as String),
      verifiedAt: json['verified_at'] == null
          ? null
          : DateTime.parse(json['verified_at'] as String),
    );

Map<String, dynamic> _$PickupRequestToJson(PickupRequest instance) =>
    <String, dynamic>{
      'id': instance.id,
      'status': instance.status,
      'scheduled_date': instance.scheduledDate.toIso8601String(),
      'time_slot': instance.timeSlot,
      'status_display': instance.statusDisplay,
      'time_slot_display': instance.timeSlotDisplay,
      'pickup_address': instance.pickupAddress,
      'address_detail': instance.addressDetail,
      'giver_name': instance.giverName,
      'item_names': instance.itemNames,
      'estimated_weight': instance.estimatedWeight,
      'actual_weight': instance.actualWeight,
      'estimated_reward': instance.estimatedReward,
      'actual_reward': instance.actualReward,
      'created_at': instance.createdAt?.toIso8601String(),
      'completed_at': instance.completedAt?.toIso8601String(),
      'verified_at': instance.verifiedAt?.toIso8601String(),
    };
