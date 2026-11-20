import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';

class ShellDestination {
  const ShellDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.path,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String path;
}

const giverDestinations = [
  ShellDestination(
    label: 'Beranda',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
    path: AppRoutes.home,
  ),
  ShellDestination(
    label: 'Setor',
    icon: Icons.recycling_outlined,
    selectedIcon: Icons.recycling_rounded,
    path: AppRoutes.waste,
  ),
  ShellDestination(
    label: 'Pickup',
    icon: Icons.local_shipping_outlined,
    selectedIcon: Icons.local_shipping_rounded,
    path: AppRoutes.pickup,
  ),
  ShellDestination(
    label: 'Dompet',
    icon: Icons.account_balance_wallet_outlined,
    selectedIcon: Icons.account_balance_wallet_rounded,
    path: AppRoutes.wallet,
  ),
  ShellDestination(
    label: 'Profil',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
    path: AppRoutes.profile,
  ),
];

const collectorDestinations = [
  ShellDestination(
    label: 'Beranda',
    icon: Icons.space_dashboard_outlined,
    selectedIcon: Icons.space_dashboard_rounded,
    path: AppRoutes.collector,
  ),
  ShellDestination(
    label: 'Tugas Saya',
    icon: Icons.assignment_outlined,
    selectedIcon: Icons.assignment_rounded,
    path: AppRoutes.collectorTasks,
  ),
  ShellDestination(
    label: 'Riwayat',
    icon: Icons.history_outlined,
    selectedIcon: Icons.history_rounded,
    path: AppRoutes.collectorHistory,
  ),
  ShellDestination(
    label: 'Profil',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
    path: AppRoutes.collectorProfile,
  ),
];
