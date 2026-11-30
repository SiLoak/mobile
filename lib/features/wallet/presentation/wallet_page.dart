import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';

class WalletPage extends StatefulWidget {
  const WalletPage({super.key});

  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  static const String _baseUrl = 'http://10.0.2.2:8000';

  bool _loading = true;
  String? _error;
  String _balance = 'Rp0';
  String _totalEarned = 'Rp0';
  String _totalWithdrawn = 'Rp0';
  String _totalDonated = 'Rp0';
  String _defaultIncentive = 'wallet';
  List<dynamic> _transactions = [];
  Map<String, dynamic>? _lastWithdrawal;

  @override
  void initState() {
    super.initState();
    _loadWallet();
  }

  String _formatRp(dynamic raw) {
    final val = double.tryParse(raw?.toString() ?? '0') ?? 0;
    final intVal = val.round();
    final str = intVal.abs().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]}.',
    );
    return '${intVal < 0 ? '-' : ''}Rp$str';
  }

  Future<void> _loadWallet() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await http.get(Uri.parse('$_baseUrl/wallet/api/'));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final rawTx = data['transactions'];
        final rawWd = data['last_withdrawal'];
        setState(() {
          _balance = _formatRp(data['balance']);
          _totalEarned = _formatRp(data['total_earned']);
          _totalWithdrawn = _formatRp(data['total_withdrawn']);
          _totalDonated = _formatRp(data['total_donated']);
          _defaultIncentive = (data['default_incentive'] ?? 'wallet')
              .toString();
          _transactions = rawTx is List ? rawTx : [];
          _lastWithdrawal = rawWd is Map<String, dynamic> ? rawWd : null;
          _loading = false;
        });
      } else {
        setState(() {
          _error = 'Gagal memuat data dompet (${res.statusCode}).';
          _loading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Tidak dapat terhubung ke server: $e';
        _loading = false;
      });
    }
  }

  Future<void> _updatePreference(String value) async {
    final prev = _defaultIncentive;
    setState(() => _defaultIncentive = value);
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/wallet/api/preference/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'default_incentive': value}),
      );
      if (res.statusCode != 200) {
        setState(() => _defaultIncentive = prev);
      }
    } catch (_) {
      setState(() => _defaultIncentive = prev);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _loadWallet,
      child: PageBody(
        children: [
          const PageHeader(
            title: 'Dompet',
            description: 'Lihat saldo insentif, tarik saldo, atau donasikan untuk kebaikan.',
          ),
          if (_error != null)
            AppCard(
              child: Text(
                _error!,
                style: theme.textTheme.bodyMedium?.copyWith(color: Colors.red),
              ),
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
                  _loading ? 'Memuat...' : _balance,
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
                      onPressed: () async {
                        await context.push(AppRoutes.walletWithdraw);
                        _loadWallet();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.navy,
                      ),
                      child: const Text('Tarik saldo'),
                    ),
                    OutlinedButton(
                      onPressed: () async {
                        await context.push(AppRoutes.walletDonate);
                        _loadWallet();
                      },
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
                _SummaryRow(
                  label: 'Total diterima',
                  value: _loading ? '...' : _totalEarned,
                ),
                const Divider(height: AppSpacing.lg),
                _SummaryRow(
                  label: 'Total ditarik',
                  value: _loading ? '...' : _totalWithdrawn,
                ),
                const Divider(height: AppSpacing.lg),
                _SummaryRow(
                  label: 'Total donasi',
                  value: _loading ? '...' : _totalDonated,
                ),
              ],
            ),
          ),
          const SectionTitle(title: 'Transaksi insentif'),
          AppCard(
            child: _transactions.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Belum ada transaksi',
                    message: 'Insentif dari setoran yang selesai dan penarikan saldo akan muncul di sini.',
                  )
                : Column(
                    children: [
                      for (int i = 0; i < _transactions.length; i++) ...[
                        if (i > 0) const Divider(height: AppSpacing.lg),
                        Builder(
                          builder: (context) {
                            final item = (_transactions[i] as Map?) ?? {};
                            return Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (item['description'] ?? '').toString(),
                                        style: theme.textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${item['status'] ?? ''} • ${item['type'] ?? ''}',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  _formatRp(item['amount']),
                                  style: theme.textTheme.titleMedium,
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ],
                  ),
          ),
          const SectionTitle(title: 'Pilihan insentif'),
          AppCard(
            child: Column(
              children: [
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  value: 'wallet',
                  groupValue: _defaultIncentive,
                  onChanged: (v) => v != null ? _updatePreference(v) : null,
                  title: const Text('Terima insentif'),
                  subtitle: const Text(
                    'Masuk ke saldo dompet dan dapat ditarik.',
                  ),
                ),
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  value: 'donation',
                  groupValue: _defaultIncentive,
                  onChanged: (v) => v != null ? _updatePreference(v) : null,
                  title: const Text('Donasikan'),
                  subtitle: const Text('Salurkan untuk program mitra SiLoak.'),
                ),
              ],
            ),
          ),
          const SectionTitle(title: 'Penarikan terakhir'),
          AppCard(
            child: _lastWithdrawal == null
                ? Text(
                    'Belum ada penarikan.',
                    style: theme.textTheme.bodyMedium,
                  )
                : Text(
                    '${_lastWithdrawal!['destination_name'] ?? ''} • ${_formatRp(_lastWithdrawal!['amount'])} (${_lastWithdrawal!['status'] ?? ''})',
                    style: theme.textTheme.bodyMedium,
                  ),
          ),
        ],
      ),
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
