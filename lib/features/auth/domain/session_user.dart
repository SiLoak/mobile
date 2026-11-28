import 'package:flutter/foundation.dart';
import 'package:siloak_mobile/core/models/user_role.dart';

@immutable
class SessionUser {
  const SessionUser({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.phoneNumber,
    required this.needsPhone,
    required this.role,
    this.pictureUrl,
  });

  factory SessionUser.fromJson(Map<String, dynamic> json) {
    return SessionUser(
      id: (json['id'] as num).toInt(),
      email: json['email'] as String? ?? '',
      firstName: json['first_name'] as String? ?? '',
      lastName: json['last_name'] as String? ?? '',
      phoneNumber: json['phone_number'] as String? ?? '',
      needsPhone: json['needs_phone'] as bool? ?? false,
      role: json['role'] == 'collector' ? UserRole.collector : UserRole.giver,
      pictureUrl: json['picture_url'] as String?,
    );
  }

  final int id;
  final String email;
  final String firstName;
  final String lastName;
  final String phoneNumber;
  final bool needsPhone;
  final UserRole role;
  final String? pictureUrl;
}
