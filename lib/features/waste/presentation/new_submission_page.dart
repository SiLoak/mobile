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
import 'package:siloak_mobile/features/waste/data/waste_api_client.dart';
import 'package:siloak_mobile/features/waste/domain/collection_point.dart';
import 'package:siloak_mobile/features/waste/domain/incentive_preference.dart';
import 'package:siloak_mobile/features/waste/domain/submission_draft.dart';
import 'package:siloak_mobile/features/waste/domain/submission_item.dart';
import 'package:siloak_mobile/features/waste/domain/waste_type.dart';
import 'package:siloak_mobile/features/waste/presentation/submission_item_editor.dart';

class NewSubmissionPage extends StatefulWidget {
  const NewSubmissionPage({super.key, this.apiClient});

  final WasteApiClient? apiClient;

  @override
  State<NewSubmissionPage> createState() => _NewSubmissionPageState();
}

class _NewSubmissionPageState extends State<NewSubmissionPage> {
  late final WasteApiClient _apiClient;
  late final bool _ownsApiClient;
  final Map<String, WasteType> _selectedTypes = {};
  final Map<String, TextEditingController> _weightControllers = {};
  final Set<String> _touchedWeights = {};
  final TextEditingController _searchController = TextEditingController();

  List<WasteType>? _wasteTypes;
  List<CollectionPoint>? _collectionPoints;
  String? _catalogError;
  String? _pointsError;
  String? _submitError;
  String _searchQuery = '';
  CollectionPoint? _selectedPoint;
  IncentivePreference _preference = IncentivePreference.wallet;
  bool _catalogLoading = true;
  bool _pointsLoading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _ownsApiClient = widget.apiClient == null;
    _apiClient = widget.apiClient ?? WasteApiClient();
    _loadWasteTypes();
    _loadCollectionPoints();
  }

  @override
  void dispose() {
    _searchController.dispose();
    for (final controller in _weightControllers.values) {
      controller.dispose();
    }
    if (_ownsApiClient) _apiClient.close();
    super.dispose();
  }

  Future<void> _loadWasteTypes() async {
    setState(() {
      _catalogLoading = true;
      _catalogError = null;
    });
    try {
      final page = await _apiClient.getWasteTypes();
      if (!mounted) return;
      setState(() {
        _wasteTypes = page.results;
        _catalogLoading = false;
      });
    } on WasteApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _catalogError = error.message;
        _catalogLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _catalogError = 'Gagal memuat jenis barang: $error';
        _catalogLoading = false;
      });
    }
  }

  Future<void> _loadCollectionPoints() async {
    setState(() {
      _pointsLoading = true;
      _pointsError = null;
    });
    try {
      final page = await _apiClient.getCollectionPoints();
      if (!mounted) return;
      setState(() {
        _collectionPoints = page.results;
        _pointsLoading = false;
      });
    } on WasteApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _pointsError = error.message;
        _pointsLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _pointsError = 'Gagal memuat titik pengumpulan: $error';
        _pointsLoading = false;
      });
    }
  }

  void _addWasteType(WasteType type) {
    if (_selectedTypes.containsKey(type.id)) return;
    if (_selectedTypes.length >= 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maksimal enam jenis barang per setoran.'),
        ),
      );
      return;
    }

    setState(() {
      _selectedTypes[type.id] = type;
      _weightControllers[type.id] = TextEditingController();
      _submitError = null;
    });
  }

  void _removeWasteType(String id) {
    setState(() {
      _selectedTypes.remove(id);
      _weightControllers.remove(id)?.dispose();
      _touchedWeights.remove(id);
      _submitError = null;
    });
  }

  void _onWeightChanged(String id) {
    setState(() {
      _touchedWeights.add(id);
      _submitError = null;
    });
  }

  double? _weightValue(String id) {
    final text = _weightControllers[id]?.text.trim().replaceAll(',', '.');
    final value = double.tryParse(text ?? '');
    if (value == null || !value.isFinite || value <= 0) return null;
    return value;
  }

  String? _weightError(String id) {
    if (!_touchedWeights.contains(id)) return null;
    final text = _weightControllers[id]?.text.trim() ?? '';
    if (text.isEmpty) return 'Masukkan perkiraan berat.';
    final value = double.tryParse(text.replaceAll(',', '.'));
    if (value == null || !value.isFinite) {
      return 'Masukkan angka yang valid.';
    }
    if (value <= 0) return 'Berat harus lebih dari nol.';
    return null;
  }

  SubmissionDraft get _draft => SubmissionDraft(
    items: _selectedTypes.entries
        .map(
          (entry) => SubmissionItem(
            wasteTypeId: entry.key,
            wasteType: entry.value,
            estimatedWeightKg: _weightValue(entry.key) ?? 0,
          ),
        )
        .toList(growable: false),
    collectionPoint: _selectedPoint,
    incentivePreference: _preference,
  );

  bool get _formIsValid {
    if (!_draft.validate().isValid) return false;
    return _selectedTypes.keys.every((id) => _weightValue(id) != null);
  }

  bool get _hasAllIncentiveRates =>
      _selectedTypes.isNotEmpty &&
      _selectedTypes.values.every((type) => type.pricePerKg != null);

  List<WasteType> get _filteredWasteTypes {
    final allTypes = _wasteTypes ?? const <WasteType>[];
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return allTypes;
    return allTypes
        .where((type) {
          return type.name.toLowerCase().contains(query) ||
              (type.category?.toLowerCase().contains(query) ?? false) ||
              (type.description?.toLowerCase().contains(query) ?? false);
        })
        .toList(growable: false);
  }

  Future<void> _submit() async {
    if (_submitting || !_formIsValid) return;
    setState(() {
      _submitting = true;
      _submitError = null;
    });

    try {
      final submission = await _apiClient.createSubmission(_draft);
      if (!mounted) return;
      final id = submission?.id.trim();
      if (id != null && id.isNotEmpty) {
        context.go('/waste/${Uri.encodeComponent(id)}');
        return;
      }

      final messenger = ScaffoldMessenger.of(context);
      context.go(AppRoutes.waste);
      messenger.showSnackBar(
        const SnackBar(content: Text('Pengajuan setoran berhasil dikirim.')),
      );
    } on WasteApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitError = error.message;
        _submitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitError = 'Gagal mengirim pengajuan: $error';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final theme = Theme.of(context);
    final pageBottom = AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom;

    return PageBody(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.lg,
        AppSpacing.page,
        pageBottom,
      ),
      children: [
        const PageHeader(
          title: 'Ajukan Setoran',
          description: 'Pilih barang yang akan disetorkan, masukkan perkiraan berat, lalu tentukan titik pengumpulan.',
        ),
        const SectionTitle(title: 'Pilih Jenis Barang'),
        _buildCatalog(theme),
        const SectionTitle(title: 'Perkiraan Berat'),
        _buildSelectedWeights(),
        const SectionTitle(title: 'Titik Pengumpulan'),
        _buildCollectionPoints(theme),
        const SectionTitle(title: 'Alokasi Insentif'),
        _buildIncentiveOptions(theme),
        const SectionTitle(title: 'Ringkasan Setoran'),
        _buildSummary(theme, draft),
        if (_submitError != null) _buildSubmitError(theme),
        FilledButton.icon(
          key: const ValueKey('submit-waste'),
          onPressed: !_formIsValid || _submitting ? null : _submit,
          icon: _submitting
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send_outlined),
          label: Text(_submitting ? 'Mengirim...' : 'Ajukan Setoran'),
        ),
      ],
    );
  }

  Widget _buildCatalog(ThemeData theme) {
    if (_catalogLoading) {
      return const AppCard(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }
    if (_catalogError != null) {
      return AppCard(
        child: EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Jenis barang gagal dimuat',
          message: _catalogError!,
          action: TextButton.icon(
            key: const ValueKey('retry-waste-types'),
            onPressed: _loadWasteTypes,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ),
      );
    }
    if (_wasteTypes == null || _wasteTypes!.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.recycling_outlined,
          title: 'Katalog belum tersedia',
          message: 'Jenis barang belum tersedia untuk dipilih saat ini.',
        ),
      );
    }

    return Column(
      children: [
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _searchQuery = value),
            decoration: const InputDecoration(
              border: InputBorder.none,
              icon: Icon(Icons.search),
              hintText: 'Cari nama atau kategori barang',
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_filteredWasteTypes.isEmpty)
          const AppCard(
            child: EmptyState(
              icon: Icons.search_off_outlined,
              title: 'Barang tidak ditemukan',
              message: 'Coba kata kunci pencarian yang lain.',
            ),
          )
        else
          for (final type in _filteredWasteTypes)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _buildWasteTypeOption(type, theme),
            ),
      ],
    );
  }

  Widget _buildWasteTypeOption(WasteType type, ThemeData theme) {
    final selected = _selectedTypes.containsKey(type.id);
    return Semantics(
      key: ValueKey('waste-type-${type.id}'),
      button: true,
      selected: selected,
      child: AppCard(
        onTap: () => _addWasteType(type),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 40,
              width: 40,
              decoration: BoxDecoration(
                color: selected ? AppColors.activePill : AppColors.container,
                shape: BoxShape.circle,
              ),
              child: Icon(
                selected ? Icons.check : Icons.recycling_outlined,
                color: AppColors.blue,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(type.name, style: theme.textTheme.titleMedium),
                  if (type.category != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      type.category!,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.blue,
                      ),
                    ),
                  ],
                  if (type.description != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(type.description!, style: theme.textTheme.bodySmall),
                  ],
                  if (type.pricePerKg != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${_formatRupiah(type.pricePerKg!)} per kg',
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    selected ? 'Sudah dipilih' : 'Ketuk untuk memilih',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: selected ? AppColors.success : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedWeights() {
    if (_selectedTypes.isEmpty) {
      return const AppCard(
        child: Text('Pilih minimal satu jenis barang dari katalog di atas.'),
      );
    }

    return Column(
      children: [
        for (final entry in _selectedTypes.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: SubmissionItemEditor(
              key: ValueKey('submission-item-${entry.key}'),
              wasteType: entry.value,
              weightController: _weightControllers[entry.key]!,
              errorText: _weightError(entry.key),
              onWeightChanged: (_) => _onWeightChanged(entry.key),
              onRemove: () => _removeWasteType(entry.key),
            ),
          ),
      ],
    );
  }

  Widget _buildCollectionPoints(ThemeData theme) {
    if (_pointsLoading) {
      return const AppCard(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }
    if (_pointsError != null) {
      return AppCard(
        child: EmptyState(
          icon: Icons.location_off_outlined,
          title: 'Titik pengumpulan gagal dimuat',
          message: _pointsError!,
          action: TextButton.icon(
            key: const ValueKey('retry-collection-points'),
            onPressed: _loadCollectionPoints,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ),
      );
    }
    if (_collectionPoints == null || _collectionPoints!.isEmpty) {
      return const AppCard(
        key: ValueKey('empty-collection-points'),
        child: EmptyState(
          icon: Icons.location_off_outlined,
          title: 'Belum ada titik pengumpulan',
          message: 'Titik pengumpulan belum tersedia untuk dipilih.',
        ),
      );
    }

    return Column(
      children: [
        for (final point in _collectionPoints!)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _buildCollectionPointOption(point, theme),
          ),
      ],
    );
  }

  Widget _buildCollectionPointOption(CollectionPoint point, ThemeData theme) {
    final selected = _selectedPoint?.id == point.id;
    return Semantics(
      key: ValueKey('collection-point-${point.id}'),
      button: true,
      selected: selected,
      child: AppCard(
        onTap: () => setState(() {
          _selectedPoint = point;
          _submitError = null;
        }),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.location_on_outlined,
              color: AppColors.blue,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(point.name, style: theme.textTheme.titleMedium),
                  if (point.address != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(point.address!, style: theme.textTheme.bodySmall),
                  ],
                  if (point.operatingHours != null) ...[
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
                  if (selected) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Dipilih untuk setoran ini',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.success,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIncentiveOptions(ThemeData theme) {
    return Column(
      children: [
        _buildPreferenceOption(
          preference: IncentivePreference.wallet,
          title: 'Masukkan ke saldo SiLoak',
          description:
              'Insentif akan masuk ke saldo dompet setelah diverifikasi.',
          icon: Icons.account_balance_wallet_outlined,
          theme: theme,
        ),
        const SizedBox(height: AppSpacing.sm),
        _buildPreferenceOption(
          preference: IncentivePreference.donation,
          title: 'Donasikan insentif',
          description:
              'Nilai insentif setoran akan dialokasikan sebagai donasi.',
          icon: Icons.volunteer_activism_outlined,
          theme: theme,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Nilai akhir insentif dihitung setelah barang ditimbang oleh petugas titik pengumpulan.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _buildPreferenceOption({
    required IncentivePreference preference,
    required String title,
    required String description,
    required IconData icon,
    required ThemeData theme,
  }) {
    final selected = _preference == preference;
    return Semantics(
      key: ValueKey('preference-${preference.apiValue}'),
      button: true,
      selected: selected,
      child: AppCard(
        onTap: () => setState(() {
          _preference = preference;
          _submitError = null;
        }),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: AppColors.blue,
            ),
            const SizedBox(width: AppSpacing.md),
            Icon(icon, color: AppColors.blue),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text(description, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummary(ThemeData theme, SubmissionDraft draft) {
    final incentiveEstimate = _hasAllIncentiveRates
        ? _formatRupiah(draft.estimatedIncentiveValue)
        : null;

    return AppCard(
      key: const ValueKey('submission-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (draft.items.isEmpty)
            Text(
              'Belum ada jenis barang yang dipilih.',
              style: theme.textTheme.bodyMedium,
            )
          else
            for (final item in draft.items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.wasteType?.name ?? item.wasteTypeId,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      '${_formatWeight(item.estimatedWeightKg)} kg',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
          const Divider(),
          _summaryRow(
            theme,
            'Total perkiraan berat',
            '${_formatWeight(draft.estimatedTotalWeightKg)} kg',
            emphasized: true,
          ),
          const SizedBox(height: AppSpacing.sm),
          _summaryRow(
            theme,
            'Titik pengumpulan',
            _selectedPoint?.name ?? 'Belum dipilih',
          ),
          const SizedBox(height: AppSpacing.sm),
          _summaryRow(theme, 'Alokasi insentif', _preference.label),
          const SizedBox(height: AppSpacing.sm),
          _summaryRow(
            theme,
            'Perkiraan insentif',
            incentiveEstimate ?? 'Belum tersedia',
            emphasized: true,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Berat dan insentif di atas merupakan perkiraan. Nilai akhir ditentukan setelah penimbangan petugas.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(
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
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(value, textAlign: TextAlign.end, style: style),
        ),
      ],
    );
  }

  Widget _buildSubmitError(ThemeData theme) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              _submitError!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }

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
      (match) => '.',
    );
    return 'Rp $grouped';
  }
}
