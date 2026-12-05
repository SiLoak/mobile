/// A collection point (titik pengumpulan) as served by `/location/api/points/`.
class CollectionPoint {
  const CollectionPoint({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.operatingHours,
    required this.isOpen,
    required this.openingLabel,
    required this.category,
    required this.categoryLabel,
    required this.distanceKm,
    required this.directionsUrl,
  });

  final int id;
  final String name;

  /// Empty when the server has no address stored for this point.
  final String address;
  final double latitude;
  final double longitude;
  final String operatingHours;
  final bool? isOpen;
  final String openingLabel;
  final String category;
  final String categoryLabel;

  /// Only set when the request carried an origin (lat/lng).
  final double? distanceKm;
  final String directionsUrl;

  bool get hasAddress => address.trim().isNotEmpty;

  factory CollectionPoint.fromJson(Map<String, dynamic> json) {
    return CollectionPoint(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      address: json['address'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      operatingHours: json['operating_hours'] as String? ?? '',
      isOpen: json['is_open'] as bool?,
      openingLabel: json['opening_label'] as String? ?? '',
      category: json['category'] as String? ?? 'lainnya',
      categoryLabel: json['category_label'] as String? ?? 'Lainnya',
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      directionsUrl: json['directions_url'] as String? ?? '',
    );
  }
}

/// The origin used to measure distance and sort points by proximity.
class GeoPoint {
  const GeoPoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

/// A place found by `/location/api/geocode/` (OpenStreetMap Nominatim).
class PlaceResult {
  const PlaceResult({
    required this.label,
    required this.latitude,
    required this.longitude,
  });

  final String label;
  final double latitude;
  final double longitude;

  GeoPoint get point => GeoPoint(latitude: latitude, longitude: longitude);

  factory PlaceResult.fromJson(Map<String, dynamic> json) {
    return PlaceResult(
      label: json['label'] as String? ?? '',
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
    );
  }
}

/// The address of a point and where it came from (`database` or `openstreetmap`).
class PointAddress {
  const PointAddress({required this.address, required this.source});

  final String address;
  final String source;

  bool get fromOpenStreetMap => source == 'openstreetmap';

  factory PointAddress.fromJson(Map<String, dynamic> json) {
    return PointAddress(
      address: json['address'] as String? ?? '',
      source: json['source'] as String? ?? 'database',
    );
  }
}

/// A service type present in a result, with how many points have it.
class PointCategory {
  const PointCategory({
    required this.value,
    required this.label,
    required this.count,
  });

  final String value;
  final String label;
  final int count;

  factory PointCategory.fromJson(Map<String, dynamic> json) {
    return PointCategory(
      value: json['value'] as String? ?? '',
      label: json['label'] as String? ?? '',
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// One page of `/location/api/points/`.
class PointsResponse {
  const PointsResponse({
    required this.count,
    required this.origin,
    required this.results,
    this.categories = const [],
  });

  final int count;
  final GeoPoint? origin;
  final List<CollectionPoint> results;

  /// Categories counted before the category filter, so every choice stays
  /// visible while one is selected.
  final List<PointCategory> categories;

  factory PointsResponse.fromJson(Map<String, dynamic> json) {
    final origin = json['origin'];
    final results = json['results'] as List<dynamic>? ?? const [];
    final categories = json['categories'] as List<dynamic>? ?? const [];
    return PointsResponse(
      count: (json['count'] as num?)?.toInt() ?? results.length,
      origin: origin is Map<String, dynamic>
          ? GeoPoint(
              latitude: (origin['latitude'] as num).toDouble(),
              longitude: (origin['longitude'] as num).toDouble(),
            )
          : null,
      results: results
          .whereType<Map<String, dynamic>>()
          .map(CollectionPoint.fromJson)
          .toList(),
      categories: categories
          .whereType<Map<String, dynamic>>()
          .map(PointCategory.fromJson)
          .where((category) => category.value.isNotEmpty)
          .toList(),
    );
  }
}
