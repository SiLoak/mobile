import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';

class WalletPage extends StatelessWidget {
  const WalletPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PageBody(
      children: [
        const PageHeader(
          title: 'Dompet',
          description: 'Lihat saldo insentif, tarik saldo, atau donasikan untuk kebaikan.',
        ),
        Container(
          decoration: BoxDecoration(
            gradient: AppColors.brandGradient,
            borderRadius: BorderRadius.circular(AppSpacing.radius),
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Saldo tersedia',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'SiLoak Wallet',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Belum tersedia',
                style: theme.textTheme.headlineLarge?.copyWith(
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton(
                    onPressed: () => context.push(AppRoutes.walletWithdraw),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.navy,
                    ),
                    child: const Text('Tarik saldo'),
                  ),
                  OutlinedButton(
                    onPressed: () => context.push(AppRoutes.walletDonate),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white, width: 1.2),
                    ),
                    child: const Text('Donasikan'),
                  ),
                ],
              ),
            ],
          ),
        ),
        AppCard(
          child: Column(
            children: [
              _SummaryRow(label: 'Total diterima', value: 'Belum tersedia'),
              const Divider(height: AppSpacing.lg),
              _SummaryRow(label: 'Total ditarik', value: 'Belum tersedia'),
              const Divider(height: AppSpacing.lg),
              _SummaryRow(label: 'Total donasi', value: 'Belum tersedia'),
            ],
          ),
        ),
        const SectionTitle(title: 'Transaksi insentif'),
        AppCard(
          child: EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'Belum ada transaksi',
            message: 'Insentif dari setoran yang selesai dan penarikan saldo akan muncul di sini.',
          ),
        ),
        const SectionTitle(title: 'Pilihan insentif'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PreferenceRow(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Terima insentif',
                description: 'Masuk ke saldo dompet dan dapat ditarik.',
              ),
              const Divider(height: AppSpacing.lg),
              _PreferenceRow(
                icon: Icons.volunteer_activism_outlined,
                title: 'Donasikan',
                description: 'Salurkan untuk program mitra SiLoak.',
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Pilihan awal akan tersimpan setelah modul data terhubung.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SectionTitle(title: 'Penarikan terakhir'),
        AppCard(
          child: Text(
            'Belum ada penarikan.',
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
        Text(value, style: theme.textTheme.titleMedium),
      ],
    );
  }
}

class _PreferenceRow extends StatelessWidget {
  const _PreferenceRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.blue, size: 20),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(description, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
