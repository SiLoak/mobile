// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_client.dart';
import 'package:siloak_mobile/features/waste/domain/collection_point.dart';
import 'package:siloak_mobile/features/waste/domain/submission.dart';
import 'package:siloak_mobile/features/waste/domain/submission_draft.dart';
import 'package:siloak_mobile/features/waste/domain/submission_item.dart';
import 'package:siloak_mobile/features/waste/domain/submission_status.dart';
import 'package:siloak_mobile/features/waste/domain/waste_type.dart';
import 'package:siloak_mobile/features/waste/presentation/new_submission_page.dart';
import 'package:siloak_mobile/features/waste/presentation/submission_status_badge.dart';

class EditSubmissionPage extends StatefulWidget {
  const EditSubmissionPage({
    super.key,
    required this.submissionId,
    this.apiClient,
  });

  final String submissionId;
  final WasteApiClient? apiClient;

  @override
  State<EditSubmissionPage> createState() => _EditSubmissionPageState();
}

class _EditSubmissionPageState extends State<EditSubmissionPage> {
  late final WasteApiClient _apiClient;
  late final bool _ownsApiClient;
  Submission? _submission;
  Submission? _originalSubmission;
  String? _loadError;
  String? _conflictMessage;
  int _loadGeneration = 0;
  int _formGeneration = 0;
  bool _loading = true;
  bool _notFound = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ownsApiClient = widget.apiClient == null;
    _apiClient = widget.apiClient ?? WasteApiClient();
    if (widget.submissionId.trim().isEmpty) {
      _loading = false;
      _loadError = 'Nomor pengajuan tidak valid.';
    } else {
      _loadSubmission();
    }
  }

  @override
  void didUpdateWidget(covariant EditSubmissionPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.submissionId != widget.submissionId) {
      _submission = null;
      _originalSubmission = null;
      _loadError = null;
      _notFound = false;
      _loading = true;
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
    setState(() {
      _loading = true;
      _loadError = null;
      _notFound = false;
      _conflictMessage = null;
    });

    try {
      final submission = await _apiClient.getSubmission(widget.submissionId);
      if (!mounted || generation != _loadGeneration) return;
      if (submission.id.isNotEmpty && submission.id != widget.submissionId) {
        setState(() {
          _loading = false;
          _loadError = 'Data pengajuan tidak sesuai dengan nomor yang diminta.';
        });
        return;
      }
      setState(() {
        _submission = submission;
        _originalSubmission = submission;
        _loading = false;
        _formGeneration++;
      });
    } on WasteApiException catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loading = false;
        _notFound = error.statusCode == 404;
        _loadError = error.message;
      });
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loading = false;
        _loadError = 'Gagal memuat pengajuan: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final submission = _submission;
    if (_loading) {
      return const PageBody(
        children: [
          PageHeader(
            title: 'Ubah Pengajuan',
            description: 'Memuat data pengajuan setoran.',
          ),
          AppCard(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: CircularProgressIndicator(),
              ),
            ),
          ),
        ],
      );
    }
    if (_loadError != null || submission == null) {
      return PageBody(
        children: [
          const PageHeader(
            title: 'Ubah Pengajuan',
            description: 'Periksa kembali data pengajuan setoran.',
          ),
          EmptyState(
            icon: _notFound
                ? Icons.search_off_outlined
                : Icons.cloud_off_outlined,
            title: _notFound
                ? 'Pengajuan tidak ditemukan'
                : 'Pengajuan gagal dimuat',
            message: _loadError ?? 'Data pengajuan tidak tersedia.',
            action: widget.submissionId.trim().isEmpty
                ? null
                : TextButton.icon(
                    key: const ValueKey('retry-edit-submission'),
                    onPressed: _loadSubmission,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi'),
                  ),
          ),
        ],
      );
    }
    if (!submission.canBeEdited) {
      return PageBody(
        children: [
          PageHeader(
            title: 'Ubah Setoran #${submission.id}',
            description: 'Pengajuan ini tidak lagi dapat diubah.',
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SubmissionStatusBadge(status: submission.status),
                const SizedBox(height: AppSpacing.md),
                Text(
                  _editUnavailableMessage(submission.status),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        if (_conflictMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.sm,
              AppSpacing.page,
              0,
            ),
            child: AppCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.warning_amber_outlined,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      _conflictMessage!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('reload-conflicted-submission'),
                    onPressed: _loadSubmission,
                    child: const Text('Muat ulang'),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: NewSubmissionPage(
            key: ValueKey('edit-form-$_formGeneration'),
            apiClient: _apiClient,
            initialDraft: _draftFromSubmission(submission),
            onSubmitDraft: _saveChanges,
            pageTitle: 'Ubah Setoran #${submission.id}',
            pageDescription: 'Perbarui barang, berat perkiraan, titik pengumpulan, atau alokasi insentif.',
            submitLabel: 'Simpan Perubahan',
            confirmDiscardChanges: true,
            submissionEnabled: !_saving && _conflictMessage == null,
          ),
        ),
      ],
    );
  }

  SubmissionDraft _draftFromSubmission(Submission submission) {
    final items = submission.items
        .map((item) {
          final originalType = item.wasteType;
          return SubmissionItem(
            wasteTypeId: item.wasteTypeId,
            wasteType:
                originalType ??
                WasteType(
                  id: item.wasteTypeId,
                  name: 'Jenis #${item.wasteTypeId}',
                ),
            estimatedWeightKg: item.estimatedWeightKg,
          );
        })
        .toList(growable: false);
    final point =
        submission.collectionPoint ??
        (submission.collectionPointId == null
            ? null
            : CollectionPoint(id: submission.collectionPointId!, name: ''));
    return SubmissionDraft(
      items: items,
      collectionPoint: point,
      incentivePreference: submission.incentivePreference,
    );
  }

  Future<void> _saveChanges(SubmissionDraft draft) async {
    final original = _originalSubmission;
    if (original == null || _saving) return;
    if (_draftsEqual(draft, _draftFromSubmission(original))) {
      if (mounted) Navigator.of(context).pop(false);
      return;
    }

    setState(() {
      _saving = true;
      _conflictMessage = null;
    });

    try {
      final latest = await _apiClient.getSubmission(widget.submissionId);
      if (!mounted) return;
      if (!latest.canBeEdited) {
        setState(() {
          _submission = latest;
          _saving = false;
        });
        throw const WasteApiException(
          'Status pengajuan sudah berubah. Pengajuan ini tidak dapat diubah.',
          statusCode: 409,
        );
      }
      if (!_sameEditableData(latest, original)) {
        setState(() {
          _conflictMessage = 'Pengajuan berubah di server. Isianmu tetap tersimpan sementara; muat ulang sebelum melanjutkan.';
          _saving = false;
        });
        throw const WasteApiException(
          'Data pengajuan berubah. Muat ulang data terbaru sebelum menyimpan.',
          statusCode: 409,
        );
      }

      try {
        await _apiClient.updateSubmission(widget.submissionId, draft);
      } on WasteApiException catch (error) {
        if (error.statusCode == 409 || error.statusCode == 404) {
          await _refreshAfterRejectedUpdate();
        }
        rethrow;
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on WasteApiException {
      if (mounted) setState(() => _saving = false);
      rethrow;
    } catch (error) {
      if (mounted) setState(() => _saving = false);
      rethrow;
    }
  }

  Future<void> _refreshAfterRejectedUpdate() async {
    try {
      final latest = await _apiClient.getSubmission(widget.submissionId);
      if (!mounted) return;
      if (!latest.canBeEdited) {
        setState(() => _submission = latest);
        return;
      }
      if (!_sameEditableData(latest, _originalSubmission!)) {
        setState(() {
          _conflictMessage = 'Pengajuan berubah di server. Isianmu tetap tersimpan sementara; muat ulang sebelum melanjutkan.';
        });
      }
    } on WasteApiException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 404) {
        setState(() {
          _submission = null;
          _loadError = 'Pengajuan tidak ditemukan.';
          _notFound = true;
        });
      }
    }
  }

  bool _sameEditableData(Submission first, Submission second) {
    return first.canBeEdited &&
        second.canBeEdited &&
        _draftsEqual(_draftFromSubmission(first), _draftFromSubmission(second));
  }

  bool _draftsEqual(SubmissionDraft first, SubmissionDraft second) {
    if (first.collectionPoint?.id != second.collectionPoint?.id ||
        first.incentivePreference != second.incentivePreference ||
        first.items.length != second.items.length) {
      return false;
    }
    final firstItems = {
      for (final item in first.items) item.wasteTypeId: item.estimatedWeightKg,
    };
    final secondItems = {
      for (final item in second.items) item.wasteTypeId: item.estimatedWeightKg,
    };
    if (firstItems.length != secondItems.length) return false;
    for (final entry in firstItems.entries) {
      if (secondItems[entry.key] != entry.value) return false;
    }
    return true;
  }

  String _editUnavailableMessage(SubmissionStatus status) {
    switch (status) {
      case SubmissionStatus.pending:
        return 'Pengajuan masih menunggu penimbangan.';
      case SubmissionStatus.verified:
        return 'Pengajuan telah diverifikasi dan tidak dapat diubah.';
      case SubmissionStatus.canceled:
        return 'Pengajuan telah dibatalkan dan tidak dapat diubah.';
      case SubmissionStatus.unknown:
        return 'Status pengajuan tidak dikenali. Pengubahan dinonaktifkan.';
    }
  }
}
