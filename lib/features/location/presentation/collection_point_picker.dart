import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/features/location/data/device_locator.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/presentation/location_page.dart';

/// Opens the collection point list (with search, filters, map, and GPS) and
/// returns the point the user taps, or null when they go back.
///
/// For other modules, e.g. choosing a drop-off point in a waste submission:
///
/// ```dart
/// final point = await pickCollectionPoint(context);
/// if (point != null) setState(() => _point = point);
/// ```
Future<CollectionPoint?> pickCollectionPoint(
  BuildContext context, {
  LocationApiClient? client,
  DeviceLocator locator = const GeolocatorDeviceLocator(),
}) {
  return Navigator.of(context).push<CollectionPoint>(
    MaterialPageRoute(
      builder: (_) => CollectionPointPickerPage(client: client, locator: locator),
    ),
  );
}

class CollectionPointPickerPage extends StatelessWidget {
  const CollectionPointPickerPage({
    super.key,
    this.client,
    this.locator = const GeolocatorDeviceLocator(),
  });

  final LocationApiClient? client;
  final DeviceLocator locator;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pilih titik pengumpulan')),
      body: LocationPage(
        client: client,
        locator: locator,
        onOpenPoint: (point) => Navigator.of(context).pop(point),
      ),
    );
  }
}

/// A form row that shows the chosen collection point and opens
/// [pickCollectionPoint] when tapped.
class CollectionPointField extends StatelessWidget {
  const CollectionPointField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Titik pengumpulan',
    this.errorText,
    this.client,
    this.locator = const GeolocatorDeviceLocator(),
  });

  final CollectionPoint? value;
  final ValueChanged<CollectionPoint> onChanged;
  final String label;
  final String? errorText;
  final LocationApiClient? client;
  final DeviceLocator locator;

  Future<void> _pick(BuildContext context) async {
    final point = await pickCollectionPoint(context, client: client, locator: locator);
    if (point != null) onChanged(point);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final point = value;
    return InkWell(
      onTap: () => _pick(context),
      borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          prefixIcon: const Icon(Icons.location_on_outlined),
          suffixIcon: const Icon(Icons.chevron_right),
        ),
        isEmpty: point == null,
        child: point == null
            ? Text(
                'Pilih titik',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textMuted,
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(point.name, style: theme.textTheme.bodyLarge),
                  if (point.hasAddress)
                    Text(
                      point.address,
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
      ),
    );
  }
}
