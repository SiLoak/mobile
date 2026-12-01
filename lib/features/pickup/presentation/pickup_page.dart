import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_request.dart';
import 'package:siloak_mobile/features/pickup/presentation/pickup_ui.dart';
import 'package:siloak_mobile/features/pickup/presentation/pickup_detail_page.dart';

const int _historyPreviewCount = 3;

class PickupPage extends StatefulWidget {
  const PickupPage({
    super.key,
    this.api,
    this.onOpenDetail,
    this.onUnauthorized,
  });

  final PickupApiClient? api;
  final void Function(String pickupId)? onOpenDetail;
  final VoidCallback? onUnauthorized;

  @override
  State<PickupPage> createState() => _PickupPageState();
}

class _PickupPageState extends State<PickupPage> {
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
      final data = await _api.getGiverPickups();
      if (!mounted) return;
      setState(() {
        _pickups = data;
        _loading = false;
        _error = false;
        _errorDetail = null;
      });
    } catch (e, st) {
      debugPrint('PickupPage: gagal memuat pickup: $e\n$st');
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

  Future<void> _openNew() async {
    await context.push(AppRoutes.pickupNew);
    if (mounted) _load(showSpinner: false);
  }

  Future<void> _openDetail(String pickupId) async {
    await context.push<void>(AppRoutes.pickupDetail(pickupId));
    if (mounted) _load(showSpinner: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sorted = [..._pickups]..sort((a, b) => compareSchedule(b, a));
    final active = sorted.where((p) => !kFinalStatuses.contains(p.status)).toList();
    final finished = sorted.where((p) => kFinalStatuses.contains(p.status)).toList();

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: PageBody(
        children: [
          const PageHeader(
            title: 'Pickup Loak',
            description:
                'Minta petugas menjemput barang bekas dari alamatmu dan pantau statusnya.',
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _openNew,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Minta penjemputan'),
            ),
          ),
          const SectionTitle(title: 'Pickup aktif'),
          _buildList(
            items: active,
            empty: const EmptyState(
              icon: Icons.local_shipping_outlined,
              title: 'Belum ada pickup aktif',
              message:
                  'Permintaan pickup yang sedang berjalan akan tampil di sini.',
            ),
          ),
          const SectionTitle(title: 'Cara kerja pickup'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _StepRow(
                  icon: Icons.edit_calendar_outlined,
                  title: 'Ajukan alamat dan jadwal',
                  description:
                      'Tentukan alamat penjemputan, nomor HP, tanggal, dan rentang waktu.',
                ),
                const Divider(height: AppSpacing.lg),
                const _StepRow(
                  icon: Icons.person_pin_circle_outlined,
                  title: 'Petugas ditugaskan',
                  description:
                      'Petugas pengangkut menerima tugas dan menuju lokasimu.',
                ),
                const Divider(height: AppSpacing.lg),
                const _StepRow(
                  icon: Icons.scale_outlined,
                  title: 'Barang ditimbang',
                  description:
                      'Berat aktual dicatat dan insentif diproses setelah verifikasi.',
                ),
              ],
            ),
          ),
          const SectionTitle(title: 'Riwayat pickup'),
          _buildList(
            items: finished.take(_historyPreviewCount).toList(),
            empty: const EmptyState(
              icon: Icons.history_rounded,
              title: 'Belum ada riwayat pickup',
              message:
                  'Pickup yang selesai atau dibatalkan akan muncul di riwayat aktivitas.',
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.push(AppRoutes.history),
              child: const Text('Lihat riwayat aktivitas'),
            ),
          ),
          Text(
            'Status pickup mengikuti alur dari permintaan hingga penimbangan dan verifikasi.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildList({
    required List<PickupRequest> items,
    required Widget empty,
  }) {
    if (_loading) {
      return const AppCard(child: PickupLoadingRow(text: 'Memuat pickup…'));
    }
    if (_error) {
      return AppCard(
        child: PickupErrorRow(
          text: 'Gagal memuat pickup.',
          detail: _errorDetail,
          onRetry: _load,
        ),
      );
    }
    if (items.isEmpty) return AppCard(child: empty);

    return Column(
      children: [
        for (final p in items) ...[
          _PickupTile(pickup: p, onTap: () => _openDetail(p.id)),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _PickupTile extends StatelessWidget {
  const _PickupTile({required this.pickup, required this.onTap});

  final PickupRequest pickup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
            Text(
              pickup.pickupAddress.isEmpty ? '–' : pickup.pickupAddress,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 2),
            Text(
              [
                formatDateShort(pickup.scheduledDate),
                if (pickup.timeSlotDisplay.isNotEmpty) pickup.timeSlotDisplay,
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

class _StepRow extends StatelessWidget {
  const _StepRow({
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
        Container(
          height: 36,
          width: 36,
          decoration: const BoxDecoration(
            color: AppColors.container,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: AppColors.blue),
        ),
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