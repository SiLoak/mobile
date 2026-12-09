import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/history/data/activity_repository.dart';
import 'package:siloak_mobile/features/history/domain/activity_history.dart';
import 'package:siloak_mobile/features/history/presentation/activity_entry_card.dart';
import 'package:siloak_mobile/features/location/presentation/nearest_point_card.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_request.dart';
import 'package:siloak_mobile/features/pickup/presentation/pickup_ui.dart';
import 'package:siloak_mobile/features/wallet/data/wallet_api_client.dart';
import 'package:siloak_mobile/features/wallet/domain/wallet_formatters.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, this.repository, this.walletClient});

  final ActivityRepository? repository;
  final WalletApiClient? walletClient;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final ActivityRepository _repository;
  late final WalletApiClient _wallet;
  late final bool _ownsRepository;
  late final bool _ownsWallet;
  double? _balance;
  ActivityHistory? _history;
  String? _errorMessage;
  bool _loading = true;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _ownsRepository = widget.repository == null;
    _repository = widget.repository ?? ActivityRepository();
    _ownsWallet = widget.walletClient == null;
    _wallet = widget.walletClient ?? WalletApiClient();
    _load();
  }

  @override
  void dispose() {
    if (_ownsRepository) _repository.close();
    if (_ownsWallet) _wallet.close();
    super.dispose();
  }

  Future<void> _load() async {
    final hasData = _history != null || _balance != null;
    setState(() {
      _loading = !hasData;
      _refreshing = hasData;
      _errorMessage = null;
    });

    final walletFuture = _wallet.fetchSummary();
    final historyFuture = _repository.load();
    double? balance;
    ActivityHistory? history;
    Object? error;

    try {
      balance = (await walletFuture).balance;
    } catch (failure) {
      error = failure;
    }
    try {
      history = await historyFuture;
    } catch (failure) {
      error ??= failure;
    }

    if (!mounted) return;
    setState(() {
      _balance = balance ?? _balance;
      _history = history ?? _history;
      _errorMessage = error == null ? null : '$error';
      _loading = false;
      _refreshing = false;
    });
  }

  Future<void> _pushAndRefresh(String route) async {
    await context.push<void>(route);
    if (mounted) await _load();
  }

  Future<void> _openEntry(ActivityEntry entry) async {
    await context.push<void>(entry.detailRoute);
    if (mounted) await _load();
  }

  Future<void> _openPickup(String pickupId) async {
    await context.push<void>(AppRoutes.pickupDetail(pickupId));
    if (mounted) await _load();
  }

  String get _balanceText {
    final balance = _balance;
    if (balance != null) return WalletFormatters.rupiah(balance);
    return _loading ? 'Memuat…' : '—';
  }

  String _metricValue(double? value, String suffix) {
    if (value == null) return _loading ? '…' : '—';
    return '${formatWeightKg(value)}$suffix';
  }

  @override
  Widget build(BuildContext context) {
    final history = _history;
    return RefreshIndicator(
      onRefresh: _load,
      child: PageBody(
        children: [
          const PageHeader(
            eyebrow: 'Ruang penyetor',
            title: 'Halo, Penyetor!',
            description: 'Siap mengelola barang bekas hari ini?',
          ),
          if (_refreshing) const LinearProgressIndicator(),
          _BalanceCard(
            value: _balanceText,
            onTap: () => _pushAndRefresh(AppRoutes.wallet),
          ),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  icon: Icons.scale_outlined,
                  label: 'Total berat disetor',
                  value: _metricValue(
                    history?.summary.totalActualWeightKg,
                    ' kg',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _MetricCard(
                  icon: Icons.local_shipping_outlined,
                  label: 'Pickup aktif',
                  value: _metricValue(
                    history?.activePickupCount.toDouble(),
                    '',
                  ),
                ),
              ),
            ],
          ),
          const SectionTitle(title: 'Mau ngapain hari ini?'),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisExtent: 156,
              mainAxisSpacing: AppSpacing.sm,
              crossAxisSpacing: AppSpacing.sm,
            ),
            children: [
              _QuickActionCard(
                icon: Icons.directions_walk_rounded,
                title: 'Antar sendiri',
                description: 'Bawa barang ke titik pengumpulan.',
                onTap: () => _pushAndRefresh(AppRoutes.wasteNew),
              ),
              _QuickActionCard(
                icon: Icons.local_shipping_rounded,
                title: 'Minta dijemput',
                description: 'Petugas menjemput barang dari rumah.',
                onTap: () => _pushAndRefresh(AppRoutes.pickupNew),
              ),
              _QuickActionCard(
                icon: Icons.location_on_rounded,
                title: 'Cari titik',
                description: 'Temukan titik pengumpulan terdekat.',
                onTap: () => _pushAndRefresh(AppRoutes.location),
              ),
              _QuickActionCard(
                icon: Icons.volunteer_activism_rounded,
                title: 'Donasikan',
                description: 'Salurkan saldo insentifmu.',
                onTap: () => _pushAndRefresh(AppRoutes.walletDonate),
              ),
            ],
          ),
          const SectionTitle(title: 'Titik terdekat'),
          const NearestPointCard(),
          const SectionTitle(title: 'Pickup aktif'),
          _buildActivePickups(history),
          const SectionTitle(title: 'Aktivitas terbaru'),
          _buildRecentActivity(history),
        ],
      ),
    );
  }

  Widget _buildActivePickups(ActivityHistory? history) {
    if (history == null) return _loadingOrError();

    if (history.activePickups.isEmpty) {
      return AppCard(
        key: const ValueKey('dashboard-no-pickups'),
        child: EmptyState(
          icon: Icons.local_shipping_outlined,
          title: 'Belum ada pickup aktif',
          message:
              'Buat permintaan pickup dan pantau statusnya dari halaman ini.',
          action: FilledButton(
            onPressed: () => _pushAndRefresh(AppRoutes.pickupNew),
            child: const Text('Minta dijemput'),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (final pickup in history.activePickups) ...[
          _ActivePickupCard(
            pickup: pickup,
            onTap: () => _openPickup(pickup.id),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }

  Widget _buildRecentActivity(ActivityHistory? history) {
    if (history == null) return _loadingOrError();

    if (history.entries.isEmpty) {
      return AppCard(
        key: const ValueKey('dashboard-no-activity'),
        child: EmptyState(
          icon: Icons.recycling_outlined,
          title: 'Belum ada aktivitas',
          message: 'Setoran dan pickup yang kamu buat akan muncul di sini.',
          action: TextButton(
            onPressed: () => _pushAndRefresh(AppRoutes.history),
            child: const Text('Lihat riwayat'),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (final entry in history.entries.take(3)) ...[
          ActivityEntryCard(
            entry: entry,
            onTap: () => _openEntry(entry),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _pushAndRefresh(AppRoutes.history),
            child: const Text('Lihat riwayat'),
          ),
        ),
      ],
    );
  }

  Widget _loadingOrError() {
    if (_loading) {
      return const AppCard(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }
    return AppCard(
      child: EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'Data gagal dimuat',
        message: _errorMessage ?? 'Terjadi kesalahan saat memuat data.',
        action: TextButton.icon(
          key: const ValueKey('retry-dashboard'),
          onPressed: _load,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
        ),
      ),
    );
  }
}

class _ActivePickupCard extends StatelessWidget {
  const _ActivePickupCard({required this.pickup, required this.onTap});

  final PickupRequest pickup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      key: ValueKey('active-pickup-${pickup.id}'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  pickup.pickupAddress,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: PickupStatusBadge(
              label: pickup.statusDisplay,
              tone: PickupTone.forStatus(pickup.status),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${formatDateShort(pickup.scheduledDate)} · ${pickup.timeSlotDisplay}',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.value, required this.onTap});

  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: AppColors.brandGradient,
          borderRadius: BorderRadius.circular(AppSpacing.radius),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Saldo insentif',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  value,
                  style: theme.textTheme.headlineLarge?.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Lihat dompet',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    decoration: TextDecoration.underline,
                    decorationColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.blue, size: 22),
          const SizedBox(height: AppSpacing.sm),
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: const BoxDecoration(
              color: AppColors.container,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.blue, size: 20),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
