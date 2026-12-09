import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/location/data/link_opener.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/domain/service_category.dart';
import 'package:siloak_mobile/features/location/presentation/widgets/opening_badge.dart';
import 'package:siloak_mobile/features/location/presentation/widgets/static_osm_map.dart';

/// Shows one collection point and its address (fitur 3). When the server has
/// no address stored, it is looked up on OpenStreetMap through
/// `/location/api/points/:id/address/`. It also shows the point on a map with
/// its coordinates (fitur 4), its opening hours (fitur 5), and its service
/// type (fitur 6).
class PointDetailPage extends StatefulWidget {
  const PointDetailPage({
    super.key,
    required this.pointId,
    this.client,
    this.origin,
    this.openLink = openExternalLink,
  });

  final String pointId;

  /// Where the user searched from. When null it is read from the route's
  /// `?lat=&lng=` query, which the list page adds.
  final GeoPoint? origin;

  /// Injected in tests. When null the page creates and owns its own client.
  final LocationApiClient? client;

  /// Opens the OpenStreetMap directions for "Lihat rute".
  final LinkOpener openLink;

  @override
  State<PointDetailPage> createState() => _PointDetailPageState();
}

class _PointDetailPageState extends State<PointDetailPage> {
  late final LocationApiClient _client = widget.client ?? LocationApiClient();

  CollectionPoint? _point;
  bool _loading = true;
  String? _error;

  PointAddress? _address;
  bool _loadingAddress = false;
  String? _addressError;

  GeoPoint? _origin;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _origin = widget.origin ?? _originFromRoute();
    _load();
  }

  GeoPoint? _originFromRoute() {
    if (GoRouter.maybeOf(context) == null) return null;
    final query = GoRouterState.of(context).uri.queryParameters;
    final lat = double.tryParse(query['lat'] ?? '');
    final lng = double.tryParse(query['lng'] ?? '');
    if (lat == null || lng == null) return null;
    if (lat.abs() > 90 || lng.abs() > 180) return null;
    return GeoPoint(latitude: lat, longitude: lng);
  }

  @override
  void dispose() {
    if (widget.client == null) {
      _client.close();
    }
    super.dispose();
  }

  /// Loads the point. A pull-to-refresh passes [showSpinner] false so the
  /// page stays visible while it reloads.
  Future<void> _load({bool showSpinner = true}) async {
    final id = int.tryParse(widget.pointId);
    if (id == null) {
      setState(() {
        _loading = false;
        _error = 'Titik pengumpulan tidak ditemukan.';
      });
      return;
    }
    if (showSpinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final point = await _client.fetchPoint(id, origin: _origin);
      if (!mounted) return;
      setState(() {
        _point = point;
        _loading = false;
        _loadingAddress = !point.hasAddress;
        _address = point.hasAddress
            ? PointAddress(address: point.address, source: 'database')
            : null;
      });
      if (!point.hasAddress) {
        await _loadAddress();
      }
    } on LocationApiException catch (error) {
      if (!mounted) return;
      if (!showSpinner && _point != null) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(error.message)));
        return;
      }
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  Future<void> _loadAddress() async {
    final point = _point;
    if (point == null) return;
    setState(() {
      _loadingAddress = true;
      _addressError = null;
    });
    try {
      final address = await _client.fetchPointAddress(point.id);
      if (!mounted) return;
      setState(() {
        _address = address.address.trim().isEmpty ? null : address;
        _addressError = address.address.trim().isEmpty
            ? 'Alamat belum tersedia.'
            : null;
        _loadingAddress = false;
      });
    } on LocationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _addressError = error.message;
        _loadingAddress = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final point = _point;
    if (point == null) {
      return PageBody(
        children: [
          AppCard(
            child: EmptyState(
              icon: Icons.location_off_outlined,
              title: 'Gagal memuat titik',
              message: _error ?? 'Titik pengumpulan tidak ditemukan.',
              action: int.tryParse(widget.pointId) == null
                  ? null
                  : OutlinedButton(
                      onPressed: _load,
                      child: const Text('Coba lagi'),
                    ),
            ),
          ),
        ],
      );
    }

    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: PageBody(
        children: [
          PageHeader(
            eyebrow: point.categoryLabel,
            title: point.name,
            description: 'Titik pengumpulan barang bekas SiLoak.',
          ),
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 40,
                  width: 40,
                  decoration: BoxDecoration(
                    color: AppColors.container,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.radiusControl,
                    ),
                  ),
                  child: const Icon(
                    Icons.home_work_outlined,
                    color: AppColors.blue,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Alamat', style: theme.textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.xs),
                      ..._buildAddress(theme),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _buildLocationCard(context, point),
          _InfoCard(
            icon: Icons.schedule_outlined,
            title: 'Jam operasional',
            children: [
              OpeningBadge(isOpen: point.isOpen, label: point.openingLabel),
              const SizedBox(height: AppSpacing.sm),
              Text(
                point.operatingHours.trim().isEmpty
                    ? 'Jam operasional belum tersedia.'
                    : point.operatingHours.trim(),
                style: point.operatingHours.trim().isEmpty
                    ? theme.textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                      )
                    : theme.textTheme.bodyMedium,
              ),
            ],
          ),
          _InfoCard(
            icon: Icons.recycling_outlined,
            title: 'Jenis layanan',
            children: [
              Chip(
                label: Text(point.categoryLabel),
                visualDensity: VisualDensity.compact,
                backgroundColor: AppColors.container,
                side: BorderSide.none,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                serviceDescription(point.category),
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openDirections(
    BuildContext context,
    CollectionPoint point,
  ) async {
    final fromServer = Uri.tryParse(point.directionsUrl);
    final uri = fromServer != null && fromServer.hasScheme
        ? fromServer
        : directionsUri(
            point.latitude,
            point.longitude,
            originLatitude: _origin?.latitude,
            originLongitude: _origin?.longitude,
          );
    final opened = await widget.openLink(uri);
    if (opened || !context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Tidak ada aplikasi untuk membuka peta.')),
    );
  }

  Widget _buildLocationCard(BuildContext context, CollectionPoint point) {
    final theme = Theme.of(context);
    final coordinates = formatCoordinates(point.latitude, point.longitude);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Lokasi', style: theme.textTheme.titleMedium),
              ),
              if (point.distanceKm != null)
                Text(
                  '${formatDistance(point.distanceKm!)} dari lokasi asal',
                  key: const Key('point-distance'),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: AppColors.navy,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          StaticOsmMap(latitude: point.latitude, longitude: point.longitude),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              const Icon(
                Icons.my_location,
                size: 18,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Koordinat', style: theme.textTheme.bodySmall),
                    SelectableText(
                      coordinates,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Salin koordinat',
                icon: const Icon(Icons.copy_outlined),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: coordinates));
                  if (!context.mounted) return;
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    const SnackBar(content: Text('Koordinat disalin.')),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('point-directions'),
              onPressed: () => _openDirections(context, point),
              icon: const Icon(Icons.directions_outlined),
              label: const Text('Lihat rute'),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildAddress(ThemeData theme) {
    if (_loadingAddress) {
      return [
        Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Mencari alamat di OpenStreetMap...',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ];
    }
    final address = _address;
    if (address != null) {
      return [
        SelectableText(address.address, style: theme.textTheme.bodyMedium),
        if (address.fromOpenStreetMap) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Sumber: OpenStreetMap',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textMuted,
            ),
          ),
        ],
      ];
    }
    return [
      Text(
        _addressError ?? 'Alamat belum tersedia.',
        style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
      ),
      const SizedBox(height: AppSpacing.xs),
      TextButton(
        style: TextButton.styleFrom(padding: EdgeInsets.zero),
        onPressed: _loadAddress,
        child: const Text('Muat ulang alamat'),
      ),
    ];
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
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
            child: Icon(icon, color: AppColors.blue),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                ...children,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
