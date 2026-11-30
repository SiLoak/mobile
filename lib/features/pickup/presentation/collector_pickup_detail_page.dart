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
import 'package:siloak_mobile/features/pickup/domain/pickup_detail.dart';
import 'package:siloak_mobile/features/pickup/presentation/pickup_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class CollectorPickupDetailPage extends StatefulWidget {
  const CollectorPickupDetailPage({
    super.key,
    required this.pickupId,
    this.api,
    this.onUnauthorized,
  });

  final String pickupId;
  final PickupApiClient? api;
  final VoidCallback? onUnauthorized;

  @override
  State<CollectorPickupDetailPage> createState() =>
      _CollectorPickupDetailPageState();
}

class _CollectorPickupDetailPageState extends State<CollectorPickupDetailPage> {
  PickupDetail? _detail;
  bool _loading = true;
  bool _error = false;
  String? _errorDetail;

  /// An action (accept/status/weighing/cancel) is in flight.
  bool _busy = false;

  /// Error of the last action, shown inside the page (like the web banner).
  String? _actionError;

  /// Error of the weighing form, shown inside its card.
  String? _weighingError;

  final _noteController = TextEditingController();
  final _weighingFormKey = GlobalKey<FormState>();
  final Map<int, TextEditingController> _weightControllers = {};

  late final PickupApiClient _api = widget.api ?? PickupApiClient();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _noteController.dispose();
    for (final c in _weightControllers.values) {
      c.dispose();
    }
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
      final data = await _api.getPickupDetail(widget.pickupId);
      if (!mounted) return;
      for (final item in data.items) {
        _weightControllers.putIfAbsent(
          item.id,
          () => TextEditingController(
            text: item.actualWeight?.toStringAsFixed(2) ?? '',
          ),
        );
      }
      setState(() {
        _detail = data;
        _loading = false;
        _error = false;
      });
    } catch (e, st) {
      debugPrint('CollectorPickupDetail: gagal memuat detail: $e\n$st');
      if (!mounted) return;
      if (e is PickupApiException && e.isUnauthorized) {
        widget.onUnauthorized?.call();
      }
      setState(() {
        _loading = false;
        _error = true;
        _errorDetail = describePickupError(e);
      });
    }
  }

  /// Runs one server action, then reloads the detail. Returns true on success.
  Future<bool> _runAction(
    Future<void> Function() action, {
    required String successMessage,
    bool weighing = false,
  }) async {
    setState(() {
      _busy = true;
      _actionError = null;
      _weighingError = null;
    });
    try {
      await action();
      if (!mounted) return true;
      _noteController.clear();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(successMessage)));
      await _load(showSpinner: false);
      return true;
    } catch (e, st) {
      debugPrint('CollectorPickupDetail: aksi gagal: $e\n$st');
      if (!mounted) return false;
      if (e is PickupApiException && e.isUnauthorized) {
        widget.onUnauthorized?.call();
      }
      final message = describePickupError(e) ?? 'Terjadi kesalahan. Coba lagi.';
      setState(() {
        if (weighing) {
          _weighingError = message;
        } else {
          _actionError = message;
        }
      });
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _accept() async {
    final ok = await confirmPickupAction(
      context,
      message: 'Ambil tugas pickup ini?',
      confirmLabel: 'Ambil tugas',
    );
    if (!ok || !mounted) return;
    await _runAction(
      () => _api.acceptPickup(widget.pickupId),
      successMessage: 'Tugas pickup berhasil diambil.',
    );
  }

  Future<void> _changeStatus(PickupAction action) async {
    final note = _noteController.text.trim();
    if (action.needsNote && note.isEmpty) {
      setState(() => _actionError = 'Alasan wajib diisi.');
      return;
    }
    if (action.danger) {
      final ok = await confirmPickupAction(
        context,
        message: 'Tandai pickup ini gagal?',
        confirmLabel: action.label,
      );
      if (!ok || !mounted) return;
    }
    await _runAction(
      () => _api.updatePickupStatus(
        widget.pickupId,
        status: action.status,
        note: note,
      ),
      successMessage: 'Status pickup diperbarui.',
    );
  }

  Future<void> _submitWeighing(PickupDetail detail) async {
    setState(() => _weighingError = null);
    if (!(_weighingFormKey.currentState?.validate() ?? false)) return;

    final weights = <int, double>{
      for (final item in detail.items)
        item.id: double.parse(
          _weightControllers[item.id]!.text.trim().replaceAll(',', '.'),
        ),
    };

    final ok = await confirmPickupAction(
      context,
      message: 'Simpan hasil timbang dan selesaikan pickup ini?',
      confirmLabel: 'Simpan',
    );
    if (!ok || !mounted) return;

    await _runAction(
      () => _api.submitWeighing(widget.pickupId, weights: weights),
      successMessage: 'Pickup selesai diverifikasi dan insentif berhasil diproses.',
      weighing: true,
    );
  }

  Future<void> _cancel() async {
    final ok = await confirmPickupAction(
      context,
      message: 'Batalkan pickup setoran ini?',
      confirmLabel: 'Batalkan pickup',
    );
    if (!ok || !mounted) return;
    await _runAction(
      () => _api.cancelPickup(widget.pickupId, reason: _noteController.text.trim()),
      successMessage: 'Pickup dibatalkan.',
    );
  }

  Future<void> _open(Uri uri) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication)
        .catchError((_) => false);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak dapat membuka tautan ini.')),
      );
    }
  }

  void _goBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go(AppRoutes.collector);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Pickup #${shortPickupId(widget.pickupId)}'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _load(showSpinner: false),
          child: PageBody(children: _buildChildren(context)),
        ),
      ),
    );
  }

  List<Widget> _buildChildren(BuildContext context) {
    if (_loading && _detail == null) {
      return const [AppCard(child: PickupLoadingRow(text: 'Memuat detail pickup…'))];
    }
    final detail = _detail;
    if (detail == null) {
      return [
        AppCard(
          child: PickupErrorRow(
            text: 'Gagal memuat detail pickup.',
            detail: _errorDetail,
            onRetry: _load,
          ),
        ),
        _backButton(),
      ];
    }

    final showWeighing = detail.canWeigh;
    return [
      _StatusPanel(detail: detail),
      if (detail.statusReason.isNotEmpty) _ReasonCard(reason: detail.statusReason),
      if (_error)
        AppCard(
          child: PickupErrorRow(
            text: 'Data mungkin tidak terbaru. Gagal memuat ulang.',
            detail: _errorDetail,
            onRetry: () => _load(showSpinner: false),
          ),
        ),
      if (_actionError != null) _ErrorBanner(message: _actionError!),
      if (detail.canAccept) _buildAcceptCard(),
      if (detail.isAssigned && detail.actions.isNotEmpty)
        _buildActionsCard(detail),
      if (detail.isCancellable) _buildCancelButton(),
      const SectionTitle(title: 'Jadwal dan lokasi'),
      _buildLocationCard(detail),
      SectionTitle(title: showWeighing ? 'Penimbangan' : 'Rincian barang'),
      _buildItemsCard(detail, showWeighing),
      const SectionTitle(title: 'Ringkasan'),
      _buildSummaryCard(detail),
      const SectionTitle(title: 'Riwayat status'),
      _buildHistoryCard(detail),
      _backButton(),
    ];
  }

  Widget _backButton() => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _goBack,
          icon: const Icon(Icons.arrow_back_rounded),
          label: const Text('Kembali'),
        ),
      );

  // --------------------------------------------------------------------------

  Widget _buildAcceptCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pickup ini belum memiliki petugas.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton(
            onPressed: _busy ? null : _accept,
            child: const Text('Ambil tugas ini'),
          ),
        ],
      ),
    );
  }

  Widget _buildActionsCard(PickupDetail detail) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Aksi petugas', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _noteController,
            maxLength: 500,
            maxLines: 3,
            enabled: !_busy,
            decoration: const InputDecoration(
              labelText: 'Catatan atau alasan (wajib jika menandai gagal)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final action in detail.actions)
                action.danger
                    ? OutlinedButton(
                        onPressed: _busy ? null : () => _changeStatus(action),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: kPickupDangerColor,
                        ),
                        child: Text(action.label),
                      )
                    : FilledButton(
                        onPressed: _busy ? null : () => _changeStatus(action),
                        child: Text(action.label),
                      ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCancelButton() {
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton(
        onPressed: _busy ? null : _cancel,
        style: OutlinedButton.styleFrom(foregroundColor: kPickupDangerColor),
        child: const Text('Batalkan pickup'),
      ),
    );
  }

  Widget _buildLocationCard(PickupDetail d) {
    final lat = d.latitude;
    final lng = d.longitude;
    final phone = d.contactPhone;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoRow(label: 'Tanggal', value: formatDateLong(d.scheduledDate)),
          _InfoRow(
            label: 'Rentang waktu',
            value: d.timeSlotDisplay.isEmpty ? '–' : d.timeSlotDisplay,
          ),
          _InfoRow(
            label: 'Alamat',
            value: d.pickupAddress.isEmpty ? '–' : d.pickupAddress,
          ),
          if (d.addressDetail.isNotEmpty)
            _InfoRow(label: 'Detail alamat', value: d.addressDetail),
          if (d.canSeeContact && phone != null && phone.isNotEmpty)
            _InfoRow(
              label: 'Nomor HP',
              value: phone,
              onTap: () => _open(Uri(scheme: 'tel', path: phone)),
            )
          else if (!d.canSeeContact)
            const _InfoRow(
              label: 'Nomor HP',
              value: 'Tampil setelah kamu mengambil tugas ini.',
            ),
          if (lat != null && lng != null) ...[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: () => _open(
                Uri.https('www.google.com', '/maps/search/', {
                  'api': '1',
                  'query': '$lat,$lng',
                }),
              ),
              icon: const Icon(Icons.map_outlined),
              label: const Text('Buka di peta'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildItemsCard(PickupDetail d, bool showWeighing) {
    final textTheme = Theme.of(context).textTheme;

    if (d.items.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.inventory_2_outlined,
          title: 'Belum ada barang',
          message: 'Pickup ini belum memiliki rincian barang.',
        ),
      );
    }

    final rows = <Widget>[];
    for (final item in d.items) {
      final title = item.wasteTypeCategory.isEmpty
          ? item.wasteTypeName
          : '${item.wasteTypeCategory} · ${item.wasteTypeName}';
      final rate = item.unitRateSnapshot;

      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: textTheme.titleSmall),
              Text(
                'Perkiraan: ${formatKg(item.estimatedWeight)}',
                style: textTheme.bodySmall,
              ),
              if (rate != null)
                Text(
                  'Tarif saat pickup: ${formatRupiah(rate)} / kg',
                  style: textTheme.bodySmall,
                ),
              if (showWeighing) ...[
                const SizedBox(height: 6),
                TextFormField(
                  controller: _weightControllers[item.id],
                  enabled: !_busy,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Berat aktual (kg)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final parsed = double.tryParse(
                      (value ?? '').trim().replaceAll(',', '.'),
                    );
                    if (parsed == null) return 'Isi berat dengan angka.';
                    if (parsed <= 0) return 'Berat harus lebih dari 0.';
                    if (parsed > 99999999) return 'Berat terlalu besar.';
                    return null;
                  },
                ),
              ] else
                Text(
                  item.actualWeight == null
                      ? 'Belum ditimbang'
                      : 'Aktual: ${formatKg(item.actualWeight)}',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      );
      rows.add(const Divider(height: 1));
    }

    return AppCard(
      child: Form(
        key: _weighingFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...rows,
            const SizedBox(height: AppSpacing.sm),
            _InfoRow(label: 'Total perkiraan', value: formatKg(d.estimatedWeight)),
            _InfoRow(
              label: 'Total aktual',
              value: d.actualWeight == null ? 'Belum ditimbang' : formatKg(d.actualWeight),
            ),
            if (showWeighing) ...[
              if (_weighingError != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _weighingError!,
                  style: textTheme.bodySmall?.copyWith(color: kPickupDangerColor),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              FilledButton(
                onPressed: _busy ? null : () => _submitWeighing(d),
                child: Text(
                  _busy ? 'Menyimpan…' : 'Simpan hasil timbang dan selesaikan',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(PickupDetail d) {
    final textTheme = Theme.of(context).textTheme;
    final giver = d.giverName;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoRow(label: 'Nomor pickup', value: '#${shortPickupId(d.id)}'),
          _InfoRow(label: 'Status', value: d.statusDisplay),
          _InfoRow(label: 'Jumlah jenis', value: '${d.items.length}'),
          _InfoRow(
            label: 'Insentif',
            value: d.incentiveAllocationDisplay.isEmpty ? '–' : d.incentiveAllocationDisplay,
          ),
          _InfoRow(
            label: 'Petugas',
            value: (d.collectorName == null || d.collectorName!.isEmpty)
                ? 'Belum ditugaskan'
                : d.collectorName!,
          ),
          if (d.canSeeContact && !d.isOwner && giver != null && giver.isNotEmpty)
            _InfoRow(label: 'Pemberi barang', value: giver),
          const Divider(height: AppSpacing.sm * 2),
          ..._rewardBlock(d, textTheme),
        ],
      ),
    );
  }

  /// Reward text rules of detail.html.
  List<Widget> _rewardBlock(PickupDetail d, TextTheme textTheme) {
    String title;
    String? amount;
    String note;

    if (d.status == PickupStatus.completed) {
      if (d.payoutPending) {
        title = 'Penimbangan selesai · menunggu verifikasi admin';
        amount = d.actualReward == null ? null : formatRupiah(d.actualReward!);
        note = d.actualReward == null
            ? 'Tarif belum tersedia untuk menghitung insentif.'
            : 'Insentif akan diproses setelah diverifikasi.';
      } else {
        title = d.incentiveAllocation == 'wallet'
            ? 'Insentif telah dikirim ke wallet'
            : 'Insentif telah dicatat sebagai donasi';
        amount = d.actualReward == null ? null : formatRupiah(d.actualReward!);
        note = d.actualReward == null
            ? 'Pickup selesai diverifikasi, tetapi nilai insentif belum tersedia.'
            : '';
      }
    } else {
      title = 'Perkiraan insentif';
      amount = d.estimatedReward == null ? null : formatRupiah(d.estimatedReward!);
      note = 'Nilai akhir mengikuti hasil penimbangan.';
    }

    return [
      Text(title, style: textTheme.bodySmall),
      if (amount != null) Text(amount, style: textTheme.titleLarge),
      if (note.isNotEmpty) Text(note, style: textTheme.bodySmall),
    ];
  }

  Widget _buildHistoryCard(PickupDetail d) {
    if (d.statusHistory.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.history_rounded,
          title: 'Belum ada riwayat',
          message: 'Perubahan status akan tercatat di sini.',
        ),
      );
    }
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final e in d.statusHistory)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.newStatusDisplay, style: textTheme.titleSmall),
                  Text(
                    [
                      formatDateTime(e.createdAt),
                      if (e.changedByName != null && e.changedByName!.isNotEmpty)
                        e.changedByName!,
                    ].join(' · '),
                    style: textTheme.bodySmall,
                  ),
                  if (e.note.isNotEmpty) Text(e.note, style: textTheme.bodySmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ============================================================================
// Small widgets
// ============================================================================

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({required this.detail});

  final PickupDetail detail;

  static IconData _icon(String status) {
    switch (status) {
      case PickupStatus.pending:
        return Icons.hourglass_empty_rounded;
      case PickupStatus.assigned:
        return Icons.assignment_ind_outlined;
      case PickupStatus.onTheWay:
        return Icons.local_shipping_outlined;
      case PickupStatus.arrived:
        return Icons.place_outlined;
      case PickupStatus.weighing:
        return Icons.scale_outlined;
      case PickupStatus.completed:
        return Icons.check_circle_outline_rounded;
      default:
        return Icons.cancel_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tone = PickupTone.forStatus(detail.status);
    final textTheme = Theme.of(context).textTheme;
    final endDate = detail.status == PickupStatus.completed
        ? detail.completedAt
        : detail.status == PickupStatus.cancelled
            ? detail.cancelledAt
            : null;
    final endLabel =
        detail.status == PickupStatus.completed ? 'Selesai pada' : 'Dibatalkan pada';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tone.panelBg,
        border: Border.all(color: tone.panelBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_icon(detail.status), color: tone.badgeFg, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'STATUS PENJEMPUTAN',
                  style: textTheme.labelSmall?.copyWith(color: tone.badgeFg),
                ),
                Text(
                  detail.statusDisplay,
                  style: textTheme.titleLarge?.copyWith(color: tone.badgeFg),
                ),
                if (detail.statusMessage.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(detail.statusMessage, style: textTheme.bodyMedium),
                ],
                if (endDate != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '$endLabel ${formatDateTime(endDate)}',
                    style: textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReasonCard extends StatelessWidget {
  const _ReasonCard({required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PickupTone.red.panelBg,
        border: Border.all(color: PickupTone.red.panelBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        reason,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: PickupTone.red.badgeFg,
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PickupTone.red.panelBg,
        border: Border.all(color: PickupTone.red.panelBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: PickupTone.red.badgeFg, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: PickupTone.red.badgeFg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: textTheme.bodySmall),
            Text(
              value,
              style: textTheme.bodyMedium?.copyWith(
                decoration: onTap == null ? null : TextDecoration.underline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}