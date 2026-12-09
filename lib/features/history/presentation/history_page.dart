import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/history/data/activity_repository.dart';
import 'package:siloak_mobile/features/history/domain/activity_history.dart';
import 'package:siloak_mobile/features/history/presentation/activity_entry_card.dart';
import 'package:siloak_mobile/features/wallet/domain/wallet_formatters.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, this.repository});

  final ActivityRepository? repository;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  late final ActivityRepository _repository;
  late final bool _ownsRepository;
  ActivityHistory? _history;
  String? _errorMessage;
  bool _loading = true;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _ownsRepository = widget.repository == null;
    _repository = widget.repository ?? ActivityRepository();
    _load();
  }

  @override
  void dispose() {
    if (_ownsRepository) _repository.close();
    super.dispose();
  }

  Future<void> _load() async {
    final hasData = _history != null;
    setState(() {
      _loading = !hasData;
      _refreshing = hasData;
      _errorMessage = null;
    });

    try {
      final history = await _repository.load();
      if (!mounted) return;
      setState(() {
        _history = history;
        _loading = false;
        _refreshing = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = '$error';
        _loading = false;
        _refreshing = false;
      });
    }
  }

  Future<void> _openEntry(ActivityEntry entry) async {
    await context.push<void>(entry.detailRoute);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final history = _history;
    return RefreshIndicator(
      onRefresh: _load,
      child: PageBody(
        children: [
          const PageHeader(
            title: 'Riwayat aktivitas',
            description: 'Pantau setoran langsung dan pickup dalam satu riwayat.',
          ),
          if (_refreshing) const LinearProgressIndicator(),
          if (history != null) ...[
            Row(
              children: [
                Expanded(
                  child: _SummaryCard(
                    label: 'Total aktivitas',
                    value: '${history.summary.totalActivities}',
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _SummaryCard(
                    label: 'Total berat',
                    value:
                        '${formatWeightKg(history.summary.totalActualWeightKg)} kg',
                  ),
                ),
              ],
            ),
            _SummaryCard(
              label: 'Insentif terverifikasi',
              value: WalletFormatters.rupiah(history.summary.verifiedIncentive),
            ),
          ],
          const SectionTitle(title: 'Semua aktivitas'),
          ..._buildActivities(history),
        ],
      ),
    );
  }

  List<Widget> _buildActivities(ActivityHistory? history) {
    if (_loading) {
      return const [
        AppCard(
          key: ValueKey('history-loading'),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: CircularProgressIndicator(),
            ),
          ),
        ),
      ];
    }

    if (_errorMessage != null && history == null) {
      return [
        AppCard(
          child: EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Riwayat gagal dimuat',
            message: _errorMessage!,
            action: TextButton.icon(
              key: const ValueKey('retry-history'),
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          ),
        ),
      ];
    }

    if (history == null || history.entries.isEmpty) {
      return [
        AppCard(
          key: const ValueKey('empty-history'),
          child: EmptyState(
            icon: Icons.recycling_outlined,
            title: 'Belum ada aktivitas',
            message:
                'Setoran dan permintaan pickup yang kamu buat akan muncul di sini.',
            action: FilledButton(
              onPressed: () => context.push(AppRoutes.wasteNew),
              child: const Text('Buat setoran pertama'),
            ),
          ),
        ),
      ];
    }

    return [
      if (_errorMessage != null)
        AppCard(
          child: Row(
            children: [
              const Icon(Icons.info_outline),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(_errorMessage!)),
              IconButton(
                tooltip: 'Coba muat ulang',
                onPressed: _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
      for (final entry in history.entries)
        ActivityEntryCard(entry: entry, onTap: () => _openEntry(entry)),
    ];
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xs),
          Text(value, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}
