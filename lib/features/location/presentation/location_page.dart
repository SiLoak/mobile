import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/location/data/device_locator.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/domain/service_category.dart';
import 'package:siloak_mobile/features/location/presentation/widgets/opening_badge.dart';
import 'package:siloak_mobile/features/location/presentation/widgets/static_osm_map.dart';

/// Lists collection points (fitur 1), searches them by name, address, or a
/// place looked up on OpenStreetMap (fitur 2), and shows each address
/// (fitur 3), service type (fitur 6), and opening status (fitur 5). Points
/// can be filtered by service type, opening status, and radius (fitur 7),
/// sorted from the user's GPS position (fitur 8), whose address comes from
/// OpenStreetMap through the server (fitur 9).
class LocationPage extends StatefulWidget {
  const LocationPage({
    super.key,
    this.client,
    this.locator = const GeolocatorDeviceLocator(),
    this.onOpenPoint,
  });

  /// Injected in tests. When null the page creates and owns its own client.
  final LocationApiClient? client;

  /// Reads the device position for "Gunakan lokasi saya".
  final DeviceLocator locator;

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
  bool _originIsDevice = false;
  bool _locating = false;
  String? _locateError;

  List<PointCategory> _categories = const [];
  String? _category;
  bool _openNow = false;
  double? _radiusKm;
  bool _showMap = false;
  bool _sortByName = false;

  static const _radiusChoices = [1.0, 3.0, 5.0, 10.0];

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

  /// Loads the list. A pull-to-refresh passes [showSpinner] false so the
  /// current list stays visible while it reloads.
  Future<void> _loadPoints({bool showSpinner = true}) async {
    final request = ++_request;
    if (showSpinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final response = await _client.fetchPoints(
        query: _query,
        origin: _origin?.point,
        category: _category,
        openNow: _openNow,
        radiusKm: _origin == null ? null : _radiusKm,
        sortByName: _sortByName,
      );
      if (!mounted || request != _request) return;
      setState(() {
        _points = response.results;
        _categories = response.categories;
        _loading = false;
        _error = null;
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
      _originIsDevice = false;
      _locateError = null;
      _places = const [];
      _placeError = null;
      _placeController.clear();
    });
    _loadPoints();
  }

  void _clearOrigin() {
    setState(() {
      _origin = null;
      _originIsDevice = false;
      _radiusKm = null;
      _sortByName = false;
    });
    _loadPoints();
  }

  /// Fitur 8: sort points from the device position, then (fitur 9) replace
  /// the "Lokasi saya" label with the address OpenStreetMap gives for it.
  Future<void> _useMyLocation() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _locating = true;
      _locateError = null;
    });
    final GeoPoint position;
    try {
      position = await widget.locator.currentPosition();
    } on DeviceLocationException catch (error) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locateError = error.message;
      });
      return;
    }
    if (!mounted) return;
    final origin = PlaceResult(
      label: 'Lokasi saya',
      latitude: position.latitude,
      longitude: position.longitude,
    );
    setState(() {
      _locating = false;
      _origin = origin;
      _originIsDevice = true;
      _places = const [];
      _placeError = null;
    });
    _loadPoints();

    try {
      final address = await _client.reverseGeocode(position);
      if (!mounted || address.isEmpty || !identical(_origin, origin)) return;
      setState(() {
        _origin = PlaceResult(
          label: address,
          latitude: origin.latitude,
          longitude: origin.longitude,
        );
      });
    } on LocationApiException {
      // The coordinates still work; keep the "Lokasi saya" label.
    }
  }

  void _selectCategory(String? category) {
    if (category == _category) return;
    setState(() => _category = category);
    _loadPoints();
  }

  void _toggleOpenNow(bool value) {
    setState(() => _openNow = value);
    _loadPoints();
  }

  void _selectSort({required bool byName}) {
    if (byName == _sortByName) return;
    setState(() => _sortByName = byName);
    _loadPoints();
  }

  void _selectRadius(double? radius) {
    if (radius == _radiusKm) return;
    setState(() => _radiusKm = radius);
    _loadPoints();
  }

  bool get _hasFilters =>
      _query.isNotEmpty || _category != null || _openNow || _radiusKm != null;

  void _resetFilters() {
    _queryController.clear();
    setState(() {
      _query = '';
      _category = null;
      _openNow = false;
      _radiusKm = null;
    });
    _loadPoints();
  }

  void _openPoint(CollectionPoint point) {
    final onOpenPoint = widget.onOpenPoint;
    if (onOpenPoint != null) {
      onOpenPoint(point);
    } else {
      // Carry the origin so the detail page can show the distance and a
      // route that starts from it.
      final origin = _origin;
      context.push(
        Uri(
          path: '${AppRoutes.location}/${point.id}',
          queryParameters: origin == null
              ? null
              : {
                  'lat': origin.latitude.toStringAsFixed(6),
                  'lng': origin.longitude.toStringAsFixed(6),
                },
        ).toString(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _loadPoints(showSpinner: false),
      child: PageBody(
        children: [
          const PageHeader(
            title: 'Titik pengumpulan',
            description: 'Temukan titik pengumpulan terdekat beserta alamat dan jam operasional.',
          ),
          _buildSearchCard(context),
          _buildFilters(context),
          SectionTitle(
            title: _listTitle,
            trailing: _loading || _error != null || _points.isEmpty
                ? null
                : TextButton.icon(
                    key: const Key('location-toggle-map'),
                    onPressed: () => setState(() => _showMap = !_showMap),
                    icon: Icon(
                      _showMap ? Icons.list : Icons.map_outlined,
                      size: 18,
                    ),
                    label: Text(_showMap ? 'Sembunyikan peta' : 'Peta'),
                  ),
          ),
          if (_showMap && !_loading && _error == null && _points.isNotEmpty)
            _buildMap(),
          ..._buildResults(context),
        ],
      ),
    );
  }

  String get _listTitle {
    if (_loading) return 'Daftar titik';
    final count = _points.length;
    if (_origin != null && !_sortByName) return '$count titik terdekat';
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
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('location-use-gps'),
              onPressed: _locating ? null : _useMyLocation,
              icon: _locating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.gps_fixed),
              label: Text(
                _locating ? 'Mencari lokasi...' : 'Gunakan lokasi saya',
              ),
            ),
          ),
          if (_locateError != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _locateError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.danger,
              ),
            ),
          ],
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
              avatar: Icon(
                _originIsDevice ? Icons.gps_fixed : Icons.my_location,
                size: 18,
              ),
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

  /// The listed points (nearest first when an origin is set) on one map.
  static const _mapMarkerLimit = 30;

  Widget _buildMap() {
    final origin = _origin;
    final shown = _points.take(_mapMarkerLimit).toList();
    return AppCard(
      key: const Key('location-points-map'),
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StaticOsmMap.markers(
            height: 220,
            markers: [
              if (origin != null)
                MapMarker(
                  latitude: origin.latitude,
                  longitude: origin.longitude,
                  label: origin.label,
                  isOrigin: true,
                ),
              for (final point in shown)
                MapMarker(
                  latitude: point.latitude,
                  longitude: point.longitude,
                  label: point.name,
                  onTap: () => _openPoint(point),
                ),
            ],
          ),
          if (_points.length > shown.length)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xs,
                AppSpacing.sm,
                AppSpacing.xs,
                0,
              ),
              child: Text(
                'Peta menampilkan ${shown.length} dari ${_points.length} titik'
                '${origin != null ? ' terdekat' : ''}.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }

  /// Fitur 7: service type, "buka sekarang", and (with an origin) radius.
  Widget _buildFilters(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Saring', style: theme.textTheme.titleMedium)),
            if (_hasFilters)
              TextButton(
                onPressed: _resetFilters,
                child: const Text('Atur ulang'),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            FilterChip(
              key: const Key('location-open-now'),
              label: const Text('Buka sekarang'),
              selected: _openNow,
              onSelected: _toggleOpenNow,
            ),
            if (_origin != null)
              for (final radius in _radiusChoices)
                ChoiceChip(
                  label: Text('≤ ${radius.toStringAsFixed(0)} km'),
                  selected: _radiusKm == radius,
                  onSelected: (selected) =>
                      _selectRadius(selected ? radius : null),
                ),
          ],
        ),
        if (_origin != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Urutkan:', style: theme.textTheme.bodySmall),
              ChoiceChip(
                key: const Key('location-sort-nearest'),
                label: const Text('Terdekat'),
                selected: !_sortByName,
                onSelected: (_) => _selectSort(byName: false),
              ),
              ChoiceChip(
                key: const Key('location-sort-name'),
                label: const Text('Nama'),
                selected: _sortByName,
                onSelected: (_) => _selectSort(byName: true),
              ),
            ],
          ),
        ],
        if (_categories.isNotEmpty || _category != null) ...[
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Semua layanan'),
                  selected: _category == null,
                  onSelected: (_) => _selectCategory(null),
                ),
                for (final category in _categories) ...[
                  const SizedBox(width: AppSpacing.sm),
                  ChoiceChip(
                    key: Key('location-category-${category.value}'),
                    label: Text('${category.label} (${category.count})'),
                    selected: _category == category.value,
                    onSelected: (selected) =>
                        _selectCategory(selected ? category.value : null),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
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
      final filtered = _hasFilters;
      return [
        AppCard(
          child: EmptyState(
            icon: Icons.location_off_outlined,
            title: filtered ? 'Titik tidak ditemukan' : 'Belum ada data titik',
            message: filtered
                ? _query.isNotEmpty
                      ? 'Tidak ada titik yang cocok dengan "$_query".'
                      : 'Tidak ada titik yang cocok dengan filter ini.'
                : 'Belum ada titik pengumpulan yang aktif.',
            action: filtered
                ? OutlinedButton(
                    onPressed: _resetFilters,
                    child: const Text('Atur ulang filter'),
                  )
                : null,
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
            child: const Icon(
              Icons.location_on_outlined,
              color: AppColors.blue,
            ),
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
              formatDistance(distance),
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
