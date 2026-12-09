import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_request.dart';
import 'package:siloak_mobile/features/pickup/presentation/collector_pickup_detail_page.dart';
import 'package:siloak_mobile/features/pickup/presentation/pickup_ui.dart';

const List<({String status, String label})> _filters = [
  (status: PickupStatus.assigned, label: 'Ditugaskan'),
  (status: PickupStatus.onTheWay, label: 'Dalam perjalanan'),
  (status: PickupStatus.arrived, label: 'Tiba'),
  (status: PickupStatus.weighing, label: 'Penimbangan'),
];

class CollectorTasksPage extends StatefulWidget {
  const CollectorTasksPage({
    super.key,
    this.api,
    this.onOpenDetail,
    this.onUnauthorized,
  });

  final PickupApiClient? api;
  final void Function(String pickupId)? onOpenDetail;
  final VoidCallback? onUnauthorized;

  @override
  State<CollectorTasksPage> createState() => _CollectorTasksPageState();
}

class _CollectorTasksPageState extends State<CollectorTasksPage> {
  List<PickupRequest> _tasks = const [];
  bool _loading = true;
  bool _error = false;
  String? _errorDetail;

  String? _filter;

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
        _tasks = data.where((p) => !kFinalStatuses.contains(p.status)).toList()
          ..sort(compareSchedule);
        _loading = false;
        _error = false;
        _errorDetail = null;
      });
    } catch (e, st) {
      debugPrint('CollectorTasks: gagal memuat tugas: $e\n$st');
      if (!mounted) return;
      if (e is PickupApiException && e.isUnauthorized) {
        signOutAfterUnauthorized(context); // >>> UBAH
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

  int _countFor(String? status) => status == null
      ? _tasks.length
      : _tasks.where((p) => p.status == status).length;

  @override
  Widget build(BuildContext context) {
    final ready = !_loading && !_error;
    final visible = _filter == null
        ? _tasks
        : _tasks.where((p) => p.status == _filter).toList();

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: PageBody(
        children: [
          const PageHeader(
            title: 'Tugas saya',
            description:
                'Pickup yang sudah ditugaskan dan perlu kamu selesaikan.',
          ),
          const SectionTitle(title: 'Filter tugas'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              ChoiceChip(
                label: Text(ready ? 'Semua (${_countFor(null)})' : 'Semua'),
                selected: _filter == null,
                onSelected: (_) => setState(() => _filter = null),
              ),
              for (final f in _filters)
                ChoiceChip(
                  label: Text(
                    ready ? '${f.label} (${_countFor(f.status)})' : f.label,
                  ),
                  selected: _filter == f.status,
                  onSelected: (_) => setState(() => _filter = f.status),
                ),
            ],
          ),
          ..._buildList(ready, visible),
          AppCard(
            child: Row(
              children: [
                const Expanded(child: Text('Lihat tugas yang sudah selesai')),
                TextButton(
                  onPressed: () => context.go(AppRoutes.collectorHistory),
                  child: const Text('Riwayat'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildList(bool ready, List<PickupRequest> visible) {
    if (_loading) {
      return const [
        AppCard(child: PickupLoadingRow(text: 'Memuat tugas…')),
      ];
    }
    if (_error) {
      return [
        AppCard(
          child: PickupErrorRow(
            text: 'Gagal memuat tugas.',
            detail: _errorDetail,
            onRetry: _load,
          ),
        ),
      ];
    }
    if (visible.isEmpty) {
      final filtered = _filter != null && _tasks.isNotEmpty;
      return [
        AppCard(
          child: EmptyState(
            icon: Icons.assignment_outlined,
            title: filtered ? 'Tidak ada tugas dengan status ini' : 'Belum ada tugas',
            message: filtered
                ? 'Pilih filter lain untuk melihat tugas lainnya.'
                : 'Ambil permintaan pickup dari beranda petugas untuk mulai bekerja.',
            action: filtered
                ? OutlinedButton(
                    onPressed: () => setState(() => _filter = null),
                    child: const Text('Tampilkan semua'),
                  )
                : FilledButton(
                    onPressed: () => context.go(AppRoutes.collector),
                    child: const Text('Cari permintaan'),
                  ),
          ),
        ),
      ];
    }

    return [
      for (final p in visible)
        _TaskTile(pickup: p, onTap: () => _openDetail(p.id)),
    ];
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.pickup, required this.onTap});

  final PickupRequest pickup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final address = pickup.pickupAddress.isEmpty ? '–' : pickup.pickupAddress;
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
                PickupStatusBadge(
                  label: pickup.statusDisplay.isEmpty
                      ? pickup.status
                      : pickup.statusDisplay,
                  tone: PickupTone.forStatus(pickup.status),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(address, style: textTheme.bodyMedium),
            const SizedBox(height: 2),
            Text(
              [
                formatDateShort(pickup.scheduledDate),
                if (pickup.timeSlotDisplay.isNotEmpty) pickup.timeSlotDisplay,
                if (giver != null && giver.isNotEmpty) giver,
              ].join(' · '),
              style: textTheme.bodySmall,
            ),
            if (pickup.itemNames.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(pickup.itemNames.join(', '), style: textTheme.bodySmall),
            ],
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