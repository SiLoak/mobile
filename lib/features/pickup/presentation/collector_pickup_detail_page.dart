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
  State<CollectorPickupDetailPage> createState() => _CollectorPickupDetailPageState();
}

class _CollectorPickupDetailPageState extends State<CollectorPickupDetailPage> {
  PickupDetail? _detail;
  bool _loading = true;
  bool _error = false;
  String? _errorDetail;

  bool _busy = false;

  String? _actionError;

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
        signOutAfterUnauthorized(context); 
      }
      setState(() {
        _loading = false;
        _error = true;
        _errorDetail = describePickupError(e);
      });
    }
  }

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
        signOutAfterUnauthorized(context);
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

  Future<void> _cancel(PickupDetail detail) async {
    final reason = _noteController.text.trim();
    if (detail.isAssigned && reason.isEmpty) {
      setState(() => _actionError = 'Alasan pembatalan wajib diisi.');
      return;
    }
    final ok = await confirmPickupAction(
      context,
      message: detail.isAssigned
          ? 'Batalkan tugas pickup ini?'
          : 'Batalkan pickup setoran ini?',
      confirmLabel: 'Batalkan pickup',
    );
    if (!ok || !mounted) return;
    await _runAction(
      () => _api.cancelPickup(widget.pickupId, reason: reason),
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

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: PageBody(children: _buildChildren(context)),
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
      ];
    }

    final showWeighing = detail.canWeigh;
    return [
      PickupStatusPanel(detail: detail),
      if (detail.statusReason.isNotEmpty) PickupReasonCard(reason: detail.statusReason),
      if (_error)
        AppCard(
          child: PickupErrorRow(
            text: 'Data mungkin tidak terbaru. Gagal memuat ulang.',
            detail: _errorDetail,
            onRetry: () => _load(showSpinner: false),
          ),
        ),
      if (_actionError != null) PickupErrorBanner(message: _actionError!),
      if (detail.canAccept) _buildAcceptCard(),
      if (detail.isAssigned && (detail.actions.isNotEmpty || detail.isCancellable))
        _buildActionsCard(detail),
      if (detail.isCancellable && !detail.isAssigned) _buildCancelButton(detail),
      const SectionTitle(title: 'Jadwal dan lokasi'),
      _buildLocationCard(detail),
      SectionTitle(title: showWeighing ? 'Penimbangan' : 'Rincian barang'),
      _buildItemsCard(detail, showWeighing),
      const SectionTitle(title: 'Ringkasan'),
      _buildSummaryCard(detail),
      const SectionTitle(title: 'Riwayat status'),
      PickupHistoryCard(detail: detail),
    ];
  }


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
              labelText: 'Catatan atau alasan (wajib jika menandai gagal atau membatalkan)',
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
              if (detail.isCancellable)
                OutlinedButton(
                  onPressed: _busy ? null : () => _cancel(detail),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kPickupDangerColor,
                  ),
                  child: const Text('Batalkan pickup'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCancelButton(PickupDetail detail) {
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton(
        onPressed: _busy ? null : () => _cancel(detail),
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
          PickupInfoRow(label: 'Tanggal', value: formatDateLong(d.scheduledDate)),
          PickupInfoRow(
            label: 'Rentang waktu',
            value: d.timeSlotDisplay.isEmpty ? '–' : d.timeSlotDisplay,
          ),
          PickupInfoRow(
            label: 'Alamat',
            value: d.pickupAddress.isEmpty ? '–' : d.pickupAddress,
          ),
          if (d.addressDetail.isNotEmpty)
            PickupInfoRow(label: 'Detail alamat', value: d.addressDetail),
          if (d.canSeeContact && phone != null && phone.isNotEmpty)
            PickupInfoRow(
              label: 'Nomor HP',
              value: phone,
              onTap: () => _open(Uri(scheme: 'tel', path: phone)),
            )
          else if (!d.canSeeContact)
            const PickupInfoRow(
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
            PickupInfoRow(label: 'Total perkiraan', value: formatKg(d.estimatedWeight)),
            PickupInfoRow(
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
    final giver = d.giverName;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PickupInfoRow(label: 'Nomor pickup', value: '#${shortPickupId(d.id)}'),
          PickupInfoRow(label: 'Status', value: d.statusDisplay),
          PickupInfoRow(label: 'Jumlah jenis', value: '${d.items.length}'),
          PickupInfoRow(
            label: 'Insentif',
            value: d.incentiveAllocationDisplay.isEmpty ? '–' : d.incentiveAllocationDisplay,
          ),
          PickupInfoRow(
            label: 'Petugas',
            value: (d.collectorName == null || d.collectorName!.isEmpty)
                ? 'Belum ditugaskan'
                : d.collectorName!,
          ),
          if (d.canSeeContact && !d.isOwner && giver != null && giver.isNotEmpty)
            PickupInfoRow(label: 'Pemberi barang', value: giver),
          const Divider(height: AppSpacing.sm * 2),
          PickupRewardBlock(detail: d),
        ],
      ),
    );
  }
}