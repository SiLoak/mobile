import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/features/location/data/device_locator.dart';
import 'package:siloak_mobile/features/location/data/location_api_client.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';
import 'package:siloak_mobile/features/location/domain/service_category.dart';
import 'package:siloak_mobile/features/location/presentation/widgets/static_osm_map.dart';

/// An address the user picked, with its coordinates.
class PickedLocation {
  const PickedLocation({
    required this.label,
    required this.latitude,
    required this.longitude,
  });

  final String label;
  final double latitude;
  final double longitude;

  GeoPoint get point => GeoPoint(latitude: latitude, longitude: longitude);
}

/// Lets the user pick an address from their GPS position or from a place
/// search (OpenStreetMap through the server), and returns it with its
/// coordinates, or null when they go back.
///
/// For other modules, e.g. the pickup address in a pickup request:
///
/// ```dart
/// final picked = await pickLocation(context);
/// if (picked != null) setState(() => _address = picked);
/// ```
Future<PickedLocation?> pickLocation(
  BuildContext context, {
  PickedLocation? initial,
  LocationApiClient? client,
  DeviceLocator locator = const GeolocatorDeviceLocator(),
}) {
  return Navigator.of(context).push<PickedLocation>(
    MaterialPageRoute(
      builder: (_) =>
          AddressPickerPage(initial: initial, client: client, locator: locator),
    ),
  );
}

class AddressPickerPage extends StatefulWidget {
  const AddressPickerPage({
    super.key,
    this.initial,
    this.client,
    this.locator = const GeolocatorDeviceLocator(),
  });

  final PickedLocation? initial;
  final LocationApiClient? client;
  final DeviceLocator locator;

  @override
  State<AddressPickerPage> createState() => _AddressPickerPageState();
}

class _AddressPickerPageState extends State<AddressPickerPage> {
  late final LocationApiClient _client;
  late final bool _ownsClient;
  final _query = TextEditingController();

  PickedLocation? _selected;
  List<PlaceResult> _results = const [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ownsClient = widget.client == null;
    _client = widget.client ?? LocationApiClient();
    _selected = widget.initial;
  }

  @override
  void dispose() {
    _query.dispose();
    if (_ownsClient) _client.close();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await task();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useGps() => _run(() async {
    final position = await widget.locator.currentPosition();
    var label = '';
    try {
      label = await _client.reverseGeocode(position);
    } on LocationApiException {
      // Keep the coordinates even when the address lookup fails.
    }
    if (!mounted) return;
    setState(() {
      _results = const [];
      _selected = PickedLocation(
        label: label.isEmpty
            ? formatCoordinates(position.latitude, position.longitude)
            : label,
        latitude: position.latitude,
        longitude: position.longitude,
      );
    });
  });

  Future<void> _search() => _run(() async {
    FocusScope.of(context).unfocus();
    final results = await _client.geocode(_query.text);
    if (!mounted) return;
    setState(() {
      _results = results;
      if (results.isEmpty) {
        _error = 'Alamat tidak ditemukan. Coba kata kunci lain.';
      }
    });
  });

  void _choose(PlaceResult place) {
    setState(() {
      _results = const [];
      _selected = PickedLocation(
        label: place.label,
        latitude: place.latitude,
        longitude: place.longitude,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _selected;
    return Scaffold(
      appBar: AppBar(title: const Text('Pilih alamat')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          OutlinedButton.icon(
            key: const Key('address-use-gps'),
            onPressed: _busy ? null : _useGps,
            icon: const Icon(Icons.my_location),
            label: const Text('Gunakan lokasi saya'),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: const Key('address-query-field'),
            controller: _query,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              labelText: 'Cari alamat',
              hintText: 'Nama jalan, kelurahan, atau tempat',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                key: const Key('address-search'),
                tooltip: 'Cari',
                onPressed: _busy ? null : _search,
                icon: const Icon(Icons.arrow_forward),
              ),
            ),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: AppSpacing.md),
              child: LinearProgressIndicator(),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.danger,
                ),
              ),
            ),
          for (final place in _results)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.place_outlined),
              title: Text(place.label),
              onTap: () => _choose(place),
            ),
          if (selected != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('Alamat terpilih', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Text(selected.label, key: const Key('address-selected')),
            Text(
              formatCoordinates(selected.latitude, selected.longitude),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radius),
              child: StaticOsmMap(
                latitude: selected.latitude,
                longitude: selected.longitude,
                height: 180,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              key: const Key('address-confirm'),
              onPressed: () => Navigator.of(context).pop(selected),
              child: const Text('Gunakan alamat ini'),
            ),
          ],
        ],
      ),
    );
  }
}

/// A form row that shows the picked address and opens [pickLocation].
class LocationAddressField extends StatelessWidget {
  const LocationAddressField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Alamat penjemputan',
    this.errorText,
    this.client,
    this.locator = const GeolocatorDeviceLocator(),
  });

  final PickedLocation? value;
  final ValueChanged<PickedLocation> onChanged;
  final String label;
  final String? errorText;
  final LocationApiClient? client;
  final DeviceLocator locator;

  Future<void> _pick(BuildContext context) async {
    final picked = await pickLocation(
      context,
      initial: value,
      client: client,
      locator: locator,
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final picked = value;
    return InkWell(
      onTap: () => _pick(context),
      borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          prefixIcon: const Icon(Icons.home_outlined),
          suffixIcon: const Icon(Icons.chevron_right),
        ),
        isEmpty: picked == null,
        child: Text(
          picked?.label ?? 'Pilih alamat',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: picked == null
              ? theme.textTheme.bodyMedium?.copyWith(color: AppColors.textMuted)
              : theme.textTheme.bodyLarge,
        ),
      ),
    );
  }
}
