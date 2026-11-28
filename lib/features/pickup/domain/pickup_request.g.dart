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
      pickupAddress: json['pickup_address'] as String? ?? '',
      addressDetail: json['address_detail'] as String? ?? '',
      itemNames:
          (json['item_names'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      estimatedWeight: decimalFromJson(json['estimated_weight']),
      actualWeight: decimalFromJson(json['actual_weight']),
      completedAt: json['completed_at'] == null
          ? null
          : DateTime.parse(json['completed_at'] as String),
    );

Map<String, dynamic> _$PickupRequestToJson(PickupRequest instance) =>
    <String, dynamic>{
      'id': instance.id,
      'status': instance.status,
      'scheduled_date': instance.scheduledDate.toIso8601String(),
      'time_slot': instance.timeSlot,
      'pickup_address': instance.pickupAddress,
      'address_detail': instance.addressDetail,
      'item_names': instance.itemNames,
      'estimated_weight': instance.estimatedWeight,
      'actual_weight': instance.actualWeight,
      'completed_at': instance.completedAt?.toIso8601String(),
    };
