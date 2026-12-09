import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/features/location/data/device_locator.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/domain/service_category.dart';
import 'package:siloak_mobile/features/location/presentation/point_detail_page.dart';
import 'package:siloak_mobile/features/location/presentation/widgets/opening_badge.dart';

/// A card for other pages (the dashboard) that finds the collection point
/// nearest to the user. GPS is only asked for when the user taps the button,
/// so the card never shows a permission prompt on its own.
class NearestPointCard extends StatefulWidget {
  const NearestPointCard({
    super.key,
    this.client,
    this.locator = const GeolocatorDeviceLocator(),
    this.onOpenPoint,
  });

  final LocationApiClient? client;
  final DeviceLocator locator;

  /// Called with the point and the user's position instead of opening the
  /// detail page.
  final void Function(CollectionPoint point, GeoPoint origin)? onOpenPoint;

  @override
  State<NearestPointCard> createState() => _NearestPointCardState();
}

enum _Status { idle, loading, found, empty, error }

class _NearestPointCardState extends State<NearestPointCard> {
  late final LocationApiClient _client;
  late final bool _ownsClient;

  _Status _status = _Status.idle;
  CollectionPoint? _point;
  GeoPoint? _origin;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _ownsClient = widget.client == null;
    _client = widget.client ?? LocationApiClient();
  }

  @override
  void dispose() {
    if (_ownsClient) _client.close();
    super.dispose();
  }

  Future<void> _find() async {
    setState(() => _status = _Status.loading);
    try {
      final origin = await widget.locator.currentPosition();
      final response = await _client.fetchPoints(origin: origin, limit: 1);
      if (!mounted) return;
      setState(() {
        _origin = origin;
        _point = response.results.isEmpty ? null : response.results.first;
        _status = _point == null ? _Status.empty : _Status.found;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _status = _Status.error;
      });
    }
  }

  void _open(CollectionPoint point, GeoPoint origin) {
    final onOpenPoint = widget.onOpenPoint;
    if (onOpenPoint != null) {
      onOpenPoint(point, origin);
      return;
    }
    if (GoRouter.maybeOf(context) != null) {
      context.push(
        Uri(
          path: '${AppRoutes.location}/${point.id}',
          queryParameters: {
            'lat': origin.latitude.toStringAsFixed(6),
            'lng': origin.longitude.toStringAsFixed(6),
          },
        ).toString(),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Detail titik')),
          body: PointDetailPage(
            pointId: '${point.id}',
            client: widget.client,
            origin: origin,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final point = _point;
    final origin = _origin;
    if (_status == _Status.found && point != null && origin != null) {
      return AppCard(
        key: const Key('nearest-point-result'),
        onTap: () => _open(point, origin),
        child: _Found(point: point, onRefresh: _find),
      );
    }

    final theme = Theme.of(context);
    final (icon, title, message) = switch (_status) {
      _Status.empty => (
        Icons.location_off_outlined,
        'Belum ada titik di sekitarmu',
        'Coba cari titik lain di halaman titik pengumpulan.',
      ),
      _Status.error => (Icons.error_outline, 'Lokasi belum ditemukan', _error),
      _ => (
        Icons.near_me_outlined,
        'Titik terdekat',
        'Pakai lokasimu untuk menemukan titik pengumpulan terdekat.',
      ),
    };
    final loading = _status == _Status.loading;

    return AppCard(
      key: const Key('nearest-point-card'),
      child: Row(
        children: [
          Icon(icon, color: AppColors.blue),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(message, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          loading
              ? const SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : FilledButton.tonal(
                  key: const Key('nearest-point-find'),
                  onPressed: _find,
                  child: Text(_status == _Status.idle ? 'Cari' : 'Coba lagi'),
                ),
        ],
      ),
    );
  }
}

class _Found extends StatelessWidget {
  const _Found({required this.point, required this.onRefresh});

  final CollectionPoint point;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final distance = point.distanceKm;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.location_on_rounded, color: AppColors.blue),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Titik terdekat', style: theme.textTheme.labelSmall),
              Text(point.name, style: theme.textTheme.titleSmall),
              if (point.hasAddress)
                Text(
                  point.address,
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (distance != null)
                    Text(
                      formatDistance(distance),
                      key: const Key('nearest-point-distance'),
                      style: theme.textTheme.labelMedium,
                    ),
                  OpeningBadge(isOpen: point.isOpen, label: point.openingLabel),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Perbarui lokasi',
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
  }
}
