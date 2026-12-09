import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_detail.dart';
import 'package:siloak_mobile/features/pickup/presentation/pickup_ui.dart';

class PickupDetailPage extends StatefulWidget {
  const PickupDetailPage({
    super.key,
    required this.pickupId,
    this.api,
    this.onUnauthorized,
  });

  final String pickupId;
  final PickupApiClient? api;
  final VoidCallback? onUnauthorized;

  @override
  State<PickupDetailPage> createState() => _PickupDetailPageState();
}

class _PickupDetailPageState extends State<PickupDetailPage> {
  PickupDetail? _detail;
  bool _loading = true;
  bool _error = false;
  String? _errorDetail;

  bool _busy = false;
  String? _actionError;

  final _reasonController = TextEditingController();

  late final PickupApiClient _api = widget.api ?? PickupApiClient();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reasonController.dispose();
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
      setState(() {
        _detail = data;
        _loading = false;
        _error = false;
      });
    } catch (e, st) {
      debugPrint('PickupDetail: gagal memuat detail: $e\n$st');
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

  Future<void> _cancel() async {
    final ok = await confirmPickupAction(
      context,
      message: 'Batalkan pickup setoran ini?',
      confirmLabel: 'Batalkan pickup',
    );
    if (!ok || !mounted) return;

    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      await _api.cancelPickup(
        widget.pickupId,
        reason: _reasonController.text.trim(),
      );
      if (!mounted) return;
      _reasonController.clear();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Pickup dibatalkan.')));
      await _load(showSpinner: false);
    } catch (e, st) {
      debugPrint('PickupDetail: gagal membatalkan: $e\n$st');
      if (!mounted) return;
      if (e is PickupApiException && e.isUnauthorized) {
        signOutAfterUnauthorized(context);
      }
      setState(() {
        _actionError = describePickupError(e) ?? 'Terjadi kesalahan. Coba lagi.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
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

    return [
      PickupStatusPanel(detail: detail),
      if (detail.statusReason.isNotEmpty)
        PickupReasonCard(reason: detail.statusReason),
      if (_error)
        AppCard(
          child: PickupErrorRow(
            text: 'Data mungkin tidak terbaru. Gagal memuat ulang.',
            detail: _errorDetail,
            onRetry: () => _load(showSpinner: false),
          ),
        ),
      if (_actionError != null) PickupErrorBanner(message: _actionError!),
      if (detail.isCancellable) _buildCancelCard(),
      const SectionTitle(title: 'Jadwal dan lokasi'),
      _buildLocationCard(detail),
      const SectionTitle(title: 'Rincian barang'),
      _buildItemsCard(detail),
      const SectionTitle(title: 'Ringkasan'),
      _buildSummaryCard(detail),
      const SectionTitle(title: 'Riwayat status'),
      PickupHistoryCard(detail: detail),
    ];
  }

  Widget _buildCancelCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _reasonController,
            maxLength: 500,
            maxLines: 2,
            enabled: !_busy,
            decoration: const InputDecoration(
              labelText: 'Alasan pembatalan (opsional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            onPressed: _busy ? null : _cancel,
            style: OutlinedButton.styleFrom(foregroundColor: kPickupDangerColor),
            child: Text(_busy ? 'Memproses…' : 'Batalkan pickup'),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationCard(PickupDetail d) {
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
          if (phone != null && phone.isNotEmpty)
            PickupInfoRow(label: 'Nomor HP', value: phone),
        ],
      ),
    );
  }

  Widget _buildItemsCard(PickupDetail d) {
    if (d.items.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.inventory_2_outlined,
          title: 'Belum ada barang',
          message: 'Pickup ini belum memiliki rincian barang.',
        ),
      );
    }

    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final item in d.items) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.wasteTypeCategory.isEmpty
                      ? item.wasteTypeName
                      : '${item.wasteTypeCategory} · ${item.wasteTypeName}',
                    style: textTheme.titleSmall,
                  ),
                  Text(
                    'Perkiraan: ${formatKg(item.estimatedWeight)}',
                    style: textTheme.bodySmall,
                  ),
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
            const Divider(height: 1),
          ],
          const SizedBox(height: AppSpacing.sm),
          PickupInfoRow(label: 'Total perkiraan', value: formatKg(d.estimatedWeight)),
          PickupInfoRow(
            label: 'Total aktual',
            value: d.actualWeight == null
              ? 'Belum ditimbang'
              : formatKg(d.actualWeight),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(PickupDetail d) {
    final collector = d.collectorName;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PickupInfoRow(label: 'Nomor pickup', value: '#${shortPickupId(d.id)}'),
          PickupInfoRow(label: 'Status', value: d.statusDisplay),
          PickupInfoRow(label: 'Jumlah jenis', value: '${d.items.length}'),
          PickupInfoRow(
            label: 'Insentif',
            value: d.incentiveAllocationDisplay.isEmpty
                ? '–'
                : d.incentiveAllocationDisplay,
          ),
          PickupInfoRow(
            label: 'Petugas',
            value: (collector == null || collector.isEmpty)
                ? 'Belum ditugaskan'
                : collector,
          ),
          const Divider(height: AppSpacing.sm * 2),
          PickupRewardBlock(detail: d),
        ],
      ),
    );
  }
}