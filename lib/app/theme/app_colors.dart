import 'package:flutter/material.dart';

abstract final class AppColors {
  static const navy = Color(0xFF142653);
  static const blue = Color(0xFF2457D6);
  static const deepBlue = Color(0xFF203F91);
  static const page = Color(0xFFF8F9FF);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSoft = Color(0xFFF1F5F9);
  static const container = Color(0xFFE5EEFF);
  static const containerHigh = Color(0xFFDCE9FF);
  static const activePill = Color(0xFFDCE6FF);
  static const textPrimary = Color(0xFF0F172A);
  static const textBody = Color(0xFF334155);
  static const textMuted = Color(0xFF64748B);
  static const border = Color(0xFFE2E8F0);
  static const success = Color(0xFF15803D);
  static const successBackground = Color(0xFFECFDF5);
  static const successBorder = Color(0xFF86EFAC);
  static const warning = Color(0xFFB45309);
  static const warningBackground = Color(0xFFFFFBEB);
  static const warningBorder = Color(0xFFFCD34D);
  static const danger = Color(0xFFB91C1C);
  static const dangerBackground = Color(0xFFFEF2F2);
  static const dangerBorder = Color(0xFFFCA5A5);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navy, deepBlue],
  );
}
