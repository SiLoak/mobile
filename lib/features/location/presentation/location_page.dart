import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/presentation/widgets/opening_badge.dart';

/// Lists collection points (fitur 1), searches them by name, address, or a
/// place looked up on OpenStreetMap (fitur 2), and shows each address
/// (fitur 3), service type (fitur 6), and opening status (fitur 5).
class LocationPage extends StatefulWidget {
  const LocationPage({super.key, this.client, this.onOpenPoint});

  /// Injected in tests. When null the page creates and owns its own client.
  final LocationApiClient? client;

  /// Called when a point is tapped. Defaults to pushing `/location/:id`.
  final ValueChanged<CollectionPoint>? onOpenPoint;

  @override
  State<LocationPage> createState() => _LocationPageState();
}

class _LocationPageState extends State<LocationPage> {
  late final LocationApiClient _client = widget.client ?? LocationApiClient();
  final _queryController = TextEditingController();
  final _placeController = TextEditingController();

  List<CollectionPoint> _points = const [];
  bool _loading = true;
  String? _error;
  int _request = 0;

  String _query = '';
  PlaceResult? _origin;

  List<PlaceResult> _places = const [];
  bool _searchingPlace = false;
  String? _placeError;

  @override
  void initState() {
    super.initState();
    _loadPoints();
  }

  @override
  void dispose() {
    if (widget.client == null) {
      _client.close();
    }
    _queryController.dispose();
    _placeController.dispose();
    super.dispose();
  }

  Future<void> _loadPoints() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _client.fetchPoints(
        query: _query,
        origin: _origin?.point,
      );
      if (!mounted || request != _request) return;
      setState(() {
        _points = response.results;
        _loading = false;
      });
    } on LocationApiException catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  void _submitQuery([String? _]) {
    FocusScope.of(context).unfocus();
    final next = _queryController.text.trim();
    if (next == _query && _error == null) return;
    _query = next;
    _loadPoints();
  }

  void _clearQuery() {
    _queryController.clear();
    if (_query.isEmpty) return;
    _query = '';
    _loadPoints();
  }

  Future<void> _searchPlace([String? _]) async {
    FocusScope.of(context).unfocus();
    final text = _placeController.text.trim();
    if (text.length < 3) {
      setState(() {
        _places = const [];
        _placeError = 'Kata kunci minimal 3 karakter.';
      });
      return;
    }
    setState(() {
      _searchingPlace = true;
      _placeError = null;
      _places = const [];
    });
    try {
      final places = await _client.geocode(text);
      if (!mounted) return;
      setState(() {
        _places = places;
        _searchingPlace = false;
        _placeError = places.isEmpty ? 'Lokasi tidak ditemukan.' : null;
      });
    } on LocationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _searchingPlace = false;
        _placeError = error.message;
      });
    }
  }

  void _selectPlace(PlaceResult place) {
    setState(() {
      _origin = place;
      _places = const [];
      _placeError = null;
      _placeController.clear();
    });
    _loadPoints();
  }

  void _clearOrigin() {
    setState(() => _origin = null);
    _loadPoints();
  }

  void _openPoint(CollectionPoint point) {
    final onOpenPoint = widget.onOpenPoint;
    if (onOpenPoint != null) {
      onOpenPoint(point);
    } else {
      context.push('${AppRoutes.location}/${point.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageBody(
      children: [
        const PageHeader(
          title: 'Titik pengumpulan',
          description:
              'Temukan titik pengumpulan terdekat beserta alamat dan jam operasional.',
        ),
        _buildSearchCard(context),
        SectionTitle(title: _listTitle),
        ..._buildResults(context),
      ],
    );
  }

  String get _listTitle {
    if (_loading) return 'Daftar titik';
    final count = _points.length;
    if (_origin != null) return '$count titik terdekat';
    return '$count titik';
  }

  Widget _buildSearchCard(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Cari titik', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const Key('location-query-field'),
            controller: _queryController,
            textInputAction: TextInputAction.search,
            onSubmitted: _submitQuery,
            decoration: InputDecoration(
              hintText: 'Nama atau alamat titik',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _queryController,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        icon: const Icon(Icons.close),
                        onPressed: _clearQuery,
                      ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Cari berdasarkan lokasi', style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            'Masukkan nama tempat atau alamat untuk mengurutkan titik dari yang terdekat.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const Key('location-place-field'),
            controller: _placeController,
            textInputAction: TextInputAction.search,
            onSubmitted: _searchPlace,
            decoration: InputDecoration(
              hintText: 'Contoh: Margonda, Depok',
              prefixIcon: const Icon(Icons.place_outlined),
              suffixIcon: _searchingPlace
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      tooltip: 'Cari lokasi',
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: _searchPlace,
                    ),
            ),
          ),
          if (_placeError != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _placeError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.danger,
              ),
            ),
          ],
          if (_places.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            for (final place in _places)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.place, color: AppColors.blue),
                title: Text(place.label),
                onTap: () => _selectPlace(place),
              ),
          ],
          if (_origin != null) ...[
            const SizedBox(height: AppSpacing.sm),
            InputChip(
              key: const Key('location-origin-chip'),
              avatar: const Icon(Icons.my_location, size: 18),
              label: Text(
                'Dekat: ${_origin!.label}',
                overflow: TextOverflow.ellipsis,
              ),
              onDeleted: _clearOrigin,
              deleteButtonTooltipMessage: 'Hapus lokasi',
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildResults(BuildContext context) {
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_error != null) {
      return [
        AppCard(
          child: EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Gagal memuat titik',
            message: _error!,
            action: OutlinedButton(
              onPressed: _loadPoints,
              child: const Text('Coba lagi'),
            ),
          ),
        ),
      ];
    }
    if (_points.isEmpty) {
      final filtered = _query.isNotEmpty;
      return [
        AppCard(
          child: EmptyState(
            icon: Icons.location_off_outlined,
            title: filtered ? 'Titik tidak ditemukan' : 'Belum ada data titik',
            message: filtered
                ? 'Tidak ada titik yang cocok dengan "$_query".'
                : 'Belum ada titik pengumpulan yang aktif.',
          ),
        ),
      ];
    }
    return [
      for (final point in _points)
        _PointCard(point: point, onTap: () => _openPoint(point)),
    ];
  }
}

class _PointCard extends StatelessWidget {
  const _PointCard({required this.point, required this.onTap});

  final CollectionPoint point;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final distance = point.distanceKm;
    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: AppColors.container,
              borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
            ),
            child: const Icon(Icons.location_on_outlined, color: AppColors.blue),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(point.name, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  point.categoryLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.blue,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  point.hasAddress ? point.address : 'Alamat belum tersedia',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontStyle: point.hasAddress ? null : FontStyle.italic,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xs),
                OpeningBadge(isOpen: point.isOpen, label: point.openingLabel),
              ],
            ),
          ),
          if (distance != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(
              _formatDistance(distance),
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppColors.navy,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _formatDistance(double km) {
  if (km < 1) return '${(km * 1000).round()} m';
  return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
}
