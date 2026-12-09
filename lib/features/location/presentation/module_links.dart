import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/features/location/data/device_locator.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/presentation/collection_point_picker.dart';
import 'package:siloak_mobile/features/location/presentation/point_detail_page.dart';

// Small entry points into the location module for other modules' pages.

/// Opens the full collection point list (search, filters, map, nearest by
/// GPS) and hands the tapped point to [onPicked]. Used by the waste
/// submission form next to its own list of points.
class PickPointButton extends StatelessWidget {
  const PickPointButton({
    super.key,
    required this.onPicked,
    this.label = 'Cari titik terdekat atau lewat peta',
    this.client,
    this.locator = const GeolocatorDeviceLocator(),
  });

  final ValueChanged<CollectionPoint> onPicked;
  final String label;
  final LocationApiClient? client;
  final DeviceLocator locator;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: const Key('location-pick-point'),
      onPressed: () async {
        final point = await pickCollectionPoint(
          context,
          client: client,
          locator: locator,
        );
        if (point != null) onPicked(point);
      },
      icon: const Icon(Icons.travel_explore),
      label: Text(label),
    );
  }
}

/// Opens the location module's detail page (address, map, hours, route) for
/// the collection point with [pointId]. Shows nothing when the id is not a
/// server id.
class PointLocationButton extends StatelessWidget {
  const PointLocationButton({
    super.key,
    required this.pointId,
    this.label = 'Lihat lokasi dan rute',
    this.client,
  });

  final String pointId;
  final String label;
  final LocationApiClient? client;

  @override
  Widget build(BuildContext context) {
    final id = int.tryParse(pointId.trim());
    if (id == null) return const SizedBox.shrink();
    return TextButton.icon(
      key: const Key('location-open-point'),
      onPressed: () {
        if (GoRouter.maybeOf(context) != null) {
          context.push('${AppRoutes.location}/$id');
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Detail titik')),
              body: PointDetailPage(pointId: '$id', client: client),
            ),
          ),
        );
      },
      icon: const Icon(Icons.map_outlined),
      label: Text(label),
    );
  }
}
