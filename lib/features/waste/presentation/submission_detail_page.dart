// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/location/presentation/module_links.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_client.dart';
import 'package:siloak_mobile/features/waste/domain/collection_point.dart';
import 'package:siloak_mobile/features/waste/domain/submission.dart';
import 'package:siloak_mobile/features/waste/domain/submission_item.dart';
import 'package:siloak_mobile/features/waste/domain/submission_status.dart';
import 'package:siloak_mobile/features/waste/presentation/submission_status_badge.dart';

class SubmissionDetailPage extends StatefulWidget {
  const SubmissionDetailPage({
    super.key,
    required this.submissionId,
    this.apiClient,
  });

  final String submissionId;
  final WasteApiClient? apiClient;

  @override
  State<SubmissionDetailPage> createState() => _SubmissionDetailPageState();
}

class _SubmissionDetailPageState extends State<SubmissionDetailPage> {
  late final WasteApiClient _apiClient;
  late final bool _ownsApiClient;
  Submission? _submission;
  String? _errorMessage;
  int _loadGeneration = 0;
  bool _initialLoading = true;
  bool _refreshing = false;
  bool _notFound = false;
  bool _actionInProgress = false;
  bool _cancellationNeedsStatusCheck = false;
  String? _actionMessage;

  @override
  void initState() {
    super.initState();
    _ownsApiClient = widget.apiClient == null;
    _apiClient = widget.apiClient ?? WasteApiClient();
    if (widget.submissionId.trim().isEmpty) {
      _initialLoading = false;
      _errorMessage = 'Nomor pengajuan tidak valid.';
    } else {
      _loadSubmission();
    }
  }

  @override
  void didUpdateWidget(covariant SubmissionDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.submissionId != widget.submissionId) {
      _submission = null;
      _errorMessage = null;
      _notFound = false;
      _initialLoading = true;
      _loadSubmission();
    }
  }

  @override
  void dispose() {
    if (_ownsApiClient) _apiClient.close();
    super.dispose();
  }

  Future<void> _loadSubmission() async {
    final generation = ++_loadGeneration;
    final hasExistingSubmission = _submission != null;
    setState(() {
      _initialLoading = !hasExistingSubmission;
      _refreshing = hasExistingSubmission;
      _errorMessage = null;
      _notFound = false;
    });

    try {
      final result = await _apiClient.getSubmission(widget.submissionId);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _submission = result;
        _initialLoading = false;
        _refreshing = false;
        _errorMessage = null;
        _notFound = false;
        if (_cancellationNeedsStatusCheck) {
          _cancellationNeedsStatusCheck = false;
          if (result.status == SubmissionStatus.canceled) {
            _actionMessage = null;
            _showMessage('Pengajuan berhasil dibatalkan.');
          } else if (result.status == SubmissionStatus.verified) {
            _actionMessage =
                'Status pengajuan sudah berubah menjadi terverifikasi.';
          } else {
            _actionMessage = 'Server belum mengonfirmasi pembatalan. Periksa kembali status sebelum mencoba lagi.';
          }
        } else {
          _actionMessage = null;
        }
      });
    } on WasteApiException catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      if (error.statusCode == 404 && _cancellationNeedsStatusCheck) {
        _cancellationNeedsStatusCheck = false;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengajuan berhasil dibatalkan.')),
        );
        context.go(AppRoutes.waste);
        return;
      }
      setState(() {
        _initialLoading = false;
        _refreshing = false;
        _notFound = error.statusCode == 404;
        _errorMessage = _cancellationNeedsStatusCheck
            ? 'Pembatalan terkirim, tetapi statusnya belum dapat dipastikan. Muat ulang untuk memeriksa kembali.'
            : error.message;
      });
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _initialLoading = false;
        _refreshing = false;
        _notFound = false;
        _errorMessage = _cancellationNeedsStatusCheck
            ? 'Pembatalan terkirim, tetapi statusnya belum dapat dipastikan. Muat ulang untuk memeriksa kembali.'
            : 'Gagal memuat detail setoran: $error';
      });
    }
  }

  Future<void> _openEdit() async {
    final submission = _submission;
    if (submission == null ||
        !submission.canBeEdited ||
        _actionInProgress ||
        _cancellationNeedsStatusCheck) {
      return;
    }
    await context.push<bool>(
      '/waste/${Uri.encodeComponent(submission.id)}/edit',
    );
    if (mounted) await _loadSubmission();
  }

  Future<void> _cancelSubmission() async {
    final submission = _submission;
    if (submission == null ||
        !submission.canBeCanceled ||
        _actionInProgress ||
        _cancellationNeedsStatusCheck) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Batalkan pengajuan?'),
        content: const Text(
          'Pengajuan setoran ini akan dibatalkan. Tindakan ini tidak dapat diurungkan.',
        ),
        actions: [
          TextButton(
            key: const ValueKey('keep-submission'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Jangan Batalkan'),
          ),
          FilledButton(
            key: const ValueKey('confirm-cancel-submission'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Batalkan Setoran'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _actionInProgress = true;
      _actionMessage = null;
    });

    try {
      final latest = await _apiClient.getSubmission(submission.id);
      if (!mounted) return;
      if (!latest.canBeCanceled) {
        setState(() {
          _submission = latest;
          _actionMessage =
              'Status pengajuan berubah. Pembatalan tidak dapat dilanjutkan.';
        });
        return;
      }

      await _apiClient.cancelSubmission(submission.id);
      if (!mounted) return;
      setState(() => _cancellationNeedsStatusCheck = true);
      await _loadSubmission();
    } on WasteApiException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 404 || error.statusCode == 409) {
        await _loadSubmission();
        if (mounted && !_cancellationNeedsStatusCheck) {
          setState(() {
            _actionMessage = error.statusCode == 404
                ? 'Pengajuan tidak lagi tersedia.'
                : 'Status pengajuan berubah. Periksa status terbaru.';
          });
        }
      } else {
        setState(() => _actionMessage = error.message);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _actionMessage = 'Pembatalan gagal. Coba lagi: $error');
      }
    } finally {
      if (mounted) setState(() => _actionInProgress = false);
    }
  }

  void _showMessage(String message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _loadSubmission,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.lg,
          AppSpacing.page,
          AppSpacing.xl,
        ),
        children: [
          const PageHeader(
            title: 'Detail Setoran',
            description: 'Status dan rincian pengajuan setoran barang bekas.',
          ),
          if (_initialLoading)
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.6,
              child: const Center(child: CircularProgressIndicator()),
            )
          else if (_submission == null)
            _buildLoadError()
          else ...[
            if (_refreshing) const LinearProgressIndicator(),
            if (_errorMessage != null && !_cancellationNeedsStatusCheck)
              _buildRefreshError(theme),
            _buildOverview(theme, _submission!),
            const SectionTitle(title: 'Titik Pengumpulan'),
            _buildCollectionPoint(theme, _submission!.collectionPoint),
            const SectionTitle(title: 'Rincian Barang'),
            _buildItems(theme, _submission!),
            const SectionTitle(title: 'Ringkasan Setoran'),
            _buildSummary(theme, _submission!),
            if (_actionMessage != null ||
                (_cancellationNeedsStatusCheck && _errorMessage != null))
              _buildActionMessage(theme),
            if (_submission!.canBeEdited) _buildPendingActions(),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadError() {
    final isInvalidId = widget.submissionId.trim().isEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxl),
      child: EmptyState(
        icon: _notFound ? Icons.search_off_outlined : Icons.cloud_off_outlined,
        title: _notFound
            ? 'Pengajuan tidak ditemukan'
            : isInvalidId
            ? 'Nomor pengajuan tidak valid'
            : 'Detail setoran gagal dimuat',
        message:
            _errorMessage ??
            'Periksa koneksi internet, lalu coba muat ulang halaman.',
        action: isInvalidId
            ? null
            : TextButton.icon(
                key: const ValueKey('retry-submission-detail'),
                onPressed: _loadSubmission,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
      ),
    );
  }

  Widget _buildRefreshError(ThemeData theme) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: AppColors.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Pembaruan gagal: $_errorMessage',
              style: theme.textTheme.bodySmall,
            ),
          ),
          IconButton(
            tooltip: 'Coba muat ulang',
            onPressed: _loadSubmission,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
    );
  }

  Widget _buildOverview(ThemeData theme, Submission submission) {
    return AppCard(
      key: const ValueKey('submission-overview'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Setoran #${submission.id}', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          SubmissionStatusBadge(status: submission.status),
          const SizedBox(height: AppSpacing.md),
          Text(
            _statusExplanation(submission.status),
            style: theme.textTheme.bodyMedium,
          ),
          if (submission.createdAt != null) ...[
            const SizedBox(height: AppSpacing.md),
            _detailRow(
              theme,
              'Diajukan',
              _formatDateTime(submission.createdAt!),
            ),
          ],
          if (submission.updatedAt != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _detailRow(
              theme,
              'Terakhir diperbarui',
              _formatDateTime(submission.updatedAt!),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCollectionPoint(ThemeData theme, CollectionPoint? point) {
    return AppCard(
      key: const ValueKey('submission-collection-point'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (point == null)
            Text(
              'Informasi titik pengumpulan belum tersedia.',
              style: theme.textTheme.bodySmall,
            )
          else ...[
            Text(
              point.name.isEmpty ? 'Nama titik belum tersedia' : point.name,
              style: theme.textTheme.titleSmall,
            ),
            if (_hasText(point.address)) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(point.address!, style: theme.textTheme.bodySmall),
            ],
            if (_hasText(point.operatingHours)) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Jam operasional: ${point.operatingHours}',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (point.latitude != null && point.longitude != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${point.latitude}, ${point.longitude}',
                style: theme.textTheme.labelSmall,
              ),
            ],
            PointLocationButton(pointId: point.id),
          ],
        ],
      ),
    );
  }

  Widget _buildItems(ThemeData theme, Submission submission) {
    return AppCard(
      key: const ValueKey('submission-items'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (submission.items.isEmpty)
            Text(
              'Rincian jenis barang belum tersedia.',
              style: theme.textTheme.bodySmall,
            )
          else
            for (var index = 0; index < submission.items.length; index++) ...[
              if (index > 0) const Divider(height: AppSpacing.lg),
              _buildItem(theme, submission.items[index], submission.status),
            ],
        ],
      ),
    );
  }

  Widget _buildItem(
    ThemeData theme,
    SubmissionItem item,
    SubmissionStatus status,
  ) {
    final type = item.wasteType;
    final title = type?.name.trim().isNotEmpty == true
        ? type!.name
        : 'Jenis barang #${item.wasteTypeId}';
    final estimatedIncentive =
        item.reportedEstimatedIncentive ?? item.estimatedValue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleSmall),
        if (_hasText(type?.category)) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(type!.category!, style: theme.textTheme.labelMedium),
        ],
        const SizedBox(height: AppSpacing.sm),
        _detailRow(
          theme,
          'Berat perkiraan',
          '${_formatWeight(item.estimatedWeightKg)} kg',
        ),
        if (type?.pricePerKg != null ||
            item.reportedEstimatedIncentive != null) ...[
          const SizedBox(height: AppSpacing.xs),
          if (type?.pricePerKg != null)
            _detailRow(
              theme,
              'Tarif insentif',
              '${_formatRupiah(type!.pricePerKg!)} per kg',
            ),
          const SizedBox(height: AppSpacing.xs),
          _detailRow(
            theme,
            'Perkiraan insentif',
            _formatRupiah(estimatedIncentive),
          ),
        ],
        if (status == SubmissionStatus.verified &&
            item.reportedActualIncentive != null) ...[
          const SizedBox(height: AppSpacing.xs),
          _detailRow(
            theme,
            'Insentif aktual',
            _formatRupiah(item.reportedActualIncentive!),
            emphasized: true,
          ),
        ],
        if (status == SubmissionStatus.verified &&
            item.actualWeightKg != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _detailRow(
            theme,
            'Berat aktual',
            '${_formatWeight(item.actualWeightKg!)} kg',
            emphasized: true,
          ),
        ],
      ],
    );
  }

  Widget _buildSummary(ThemeData theme, Submission submission) {
    final hasEstimatedIncentive =
        submission.estimatedIncentiveAmount != null ||
        submission.items.any(
          (item) =>
              item.reportedEstimatedIncentive != null ||
              item.wasteType?.pricePerKg != null,
        );
    final hasReportedFinalIncentive =
        submission.finalIncentiveAmount != null ||
        (submission.items.isNotEmpty &&
            submission.items.every(
              (item) => item.reportedActualIncentive != null,
            ));
    final reportedFinalIncentive =
        submission.finalIncentiveAmount ??
        submission.items.fold<double>(
          0,
          (total, item) => total + (item.reportedActualIncentive ?? 0),
        );

    return AppCard(
      key: const ValueKey('submission-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _detailRow(
            theme,
            'Jumlah jenis barang',
            '${submission.items.length}',
          ),
          const SizedBox(height: AppSpacing.sm),
          _detailRow(
            theme,
            'Total perkiraan berat',
            '${_formatWeight(submission.estimatedWeightKg)} kg',
          ),
          if (submission.status == SubmissionStatus.verified &&
              submission.hasActualWeight) ...[
            const SizedBox(height: AppSpacing.sm),
            _detailRow(
              theme,
              'Total berat aktual',
              '${_formatWeight(submission.actualWeightKg)} kg',
              emphasized: true,
            ),
          ],
          if (hasEstimatedIncentive) ...[
            const SizedBox(height: AppSpacing.sm),
            _detailRow(
              theme,
              'Perkiraan total insentif',
              _formatRupiah(
                submission.estimatedIncentiveAmount ??
                    submission.items.fold<double>(
                      0,
                      (total, item) =>
                          total +
                          (item.reportedEstimatedIncentive ??
                              item.estimatedValue),
                    ),
              ),
            ),
          ],
          if (submission.status == SubmissionStatus.verified &&
              hasReportedFinalIncentive) ...[
            const Divider(height: AppSpacing.lg),
            _detailRow(
              theme,
              'Insentif akhir terverifikasi',
              _formatRupiah(reportedFinalIncentive),
              emphasized: true,
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          _detailRow(
            theme,
            'Alokasi insentif',
            submission.incentivePreference.label,
          ),
          if (submission.status == SubmissionStatus.verified) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Informasi ini menunjukkan pilihan alokasi. Status penyaluran saldo atau donasi tidak dikonfirmasi pada rincian ini.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPendingActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: const ValueKey('edit-submission'),
          onPressed: _actionInProgress || _cancellationNeedsStatusCheck
              ? null
              : _openEdit,
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Ubah Pengajuan'),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          key: const ValueKey('cancel-submission'),
          onPressed: _actionInProgress || _cancellationNeedsStatusCheck
              ? null
              : _cancelSubmission,
          icon: _actionInProgress
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.cancel_outlined),
          label: Text(
            _actionInProgress ? 'Memproses...' : 'Batalkan Pengajuan',
          ),
        ),
      ],
    );
  }

  Widget _buildActionMessage(ThemeData theme) {
    final message =
        _actionMessage ??
        (_actionInProgress
            ? 'Memeriksa status pembatalan...'
            : _errorMessage ?? 'Status pembatalan belum dapat dipastikan.');
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: AppColors.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(message, style: theme.textTheme.bodySmall)),
          if (_cancellationNeedsStatusCheck)
            IconButton(
              key: const ValueKey('retry-cancellation-status'),
              tooltip: 'Periksa status pembatalan',
              onPressed: _loadSubmission,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
    );
  }

  Widget _detailRow(
    ThemeData theme,
    String label,
    String value, {
    bool emphasized = false,
  }) {
    final style = emphasized
        ? theme.textTheme.titleSmall
        : theme.textTheme.bodySmall;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: style)),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Text(value, textAlign: TextAlign.end, style: style),
        ),
      ],
    );
  }

  String _statusExplanation(SubmissionStatus status) {
    switch (status) {
      case SubmissionStatus.pending:
        return 'Bawa barang ke titik pengumpulan yang dipilih. Petugas akan menimbangnya di lokasi.';
      case SubmissionStatus.verified:
        return 'Penimbangan telah diverifikasi petugas. Hasil aktual ditampilkan jika tersedia.';
      case SubmissionStatus.canceled:
        return 'Pengajuan ini telah dibatalkan dan tidak lagi aktif.';
      case SubmissionStatus.unknown:
        return 'Status dari server belum dikenali. Informasi tersedia hanya untuk ditinjau.';
    }
  }

  bool _hasText(String? value) => value != null && value.trim().isNotEmpty;

  String _formatWeight(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  String _formatRupiah(double value) {
    final amount = value.round().toString();
    final grouped = amount.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    return 'Rp $grouped';
  }

  String _formatDateTime(DateTime value) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final local = value.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = months[local.month - 1];
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day $month ${local.year}, $hour:$minute';
  }
}
