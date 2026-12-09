import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_request.dart';
import 'package:siloak_mobile/features/pickup/presentation/collector_pickup_detail_page.dart';
import 'package:siloak_mobile/features/pickup/presentation/pickup_ui.dart';

class CollectorHistoryPage extends StatefulWidget {
  const CollectorHistoryPage({
    super.key,
    this.api,
    this.onOpenDetail,
    this.onUnauthorized,
  });

  final PickupApiClient? api;
  final void Function(String pickupId)? onOpenDetail;
  final VoidCallback? onUnauthorized;

  @override
  State<CollectorHistoryPage> createState() => _CollectorHistoryPageState();
}

class _CollectorHistoryPageState extends State<CollectorHistoryPage> {
  List<PickupRequest> _pickups = const [];
  bool _loading = true;
  bool _error = false;
  String? _errorDetail;

  late final PickupApiClient _api = widget.api ?? PickupApiClient();

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool? _wasActive;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = TickerMode.of(context);
    if (_wasActive == false && active) _load(showSpinner: false);
    _wasActive = active;
  }

  @override
  void dispose() {
    if (widget.api == null) _api.close();
    super.dispose();
  }

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _loading = true;
        _error = false;
        _errorDetail = null;
      });
    }
    try {
      final data = await _api.getMyPickups();
      if (!mounted) return;
      setState(() {
        _pickups = [...data]..sort((a, b) => compareSchedule(b, a));
        _loading = false;
        _error = false;
        _errorDetail = null;
      });
    } catch (e, st) {
      debugPrint('CollectorHistory: gagal memuat riwayat: $e\n$st');
      if (!mounted) return;
      if (e is PickupApiException && e.isUnauthorized) {
        signOutAfterUnauthorized(context);
      }
      setState(() {
        _loading = false;
        _error = true;
        _errorDetail = describePickupError(e);
      });
    }
  }

  Future<void> _openDetail(String pickupId) async {
    await context.push<void>(AppRoutes.collectorPickupDetail(pickupId));
    if (mounted) _load(showSpinner: false);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: PageBody(
        children: [
          const PageHeader(
            title: 'Riwayat tugas',
            description: 'Semua permintaan yang pernah ditugaskan kepadamu.',
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () => context.go(AppRoutes.collector),
              child: const Text('Kembali ke antrean'),
            ),
          ),
          _buildBody(),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const AppCard(child: PickupLoadingRow(text: 'Memuat riwayat…'));
    }
    if (_error) {
      return AppCard(
        child: PickupErrorRow(
          text: 'Gagal memuat riwayat.',
          detail: _errorDetail,
          onRetry: _load,
        ),
      );
    }
    if (_pickups.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.history_rounded,
          title: 'Belum ada tugas pickup',
          message: 'Pickup yang kamu ambil akan muncul di sini.',
        ),
      );
    }
    return Column(
      children: [
        for (final p in _pickups) ...[
          _HistoryTile(pickup: p, onTap: () => _openDetail(p.id)),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

/// Badge rules of collector_history.html.
({String label, PickupTone tone}) _badgeFor(PickupRequest p) {
  final display = p.statusDisplay.isEmpty ? p.status : p.statusDisplay;
  if (p.status == PickupStatus.completed) {
    return p.verifiedAt != null
        ? (label: '$display · insentif diproses', tone: PickupTone.green)
        : (label: 'Selesai · menunggu verifikasi insentif', tone: PickupTone.amber);
  }
  if (p.status == PickupStatus.cancelled || p.status == PickupStatus.failed) {
    return (label: display, tone: PickupTone.red);
  }
  return (label: display, tone: PickupTone.blue);
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.pickup, required this.onTap});

  final PickupRequest pickup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final badge = _badgeFor(pickup);
    final giver = pickup.giverName;

    return AppCard(
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Pickup #${shortPickupId(pickup.id)}',
                  style: textTheme.titleSmall,
                ),
                PickupStatusBadge(label: badge.label, tone: badge.tone),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              pickup.pickupAddress.isEmpty ? '–' : pickup.pickupAddress,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 2),
            Text(
              [
                formatDateShort(pickup.scheduledDate),
                if (pickup.timeSlotDisplay.isNotEmpty) pickup.timeSlotDisplay,
                if (giver != null && giver.isNotEmpty) giver,
              ].join(' · '),
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Text('Lihat detail →', style: textTheme.labelLarge),
            ),
          ],
        ),
      ),
    );
  }
}