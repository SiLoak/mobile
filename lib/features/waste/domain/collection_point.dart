class CollectionPoint {
  const CollectionPoint({
    required this.id,
    required this.name,
    this.address,
    this.latitude,
    this.longitude,
    this.operatingHours,
  });

  final String id;
  final String name;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String? operatingHours;

  factory CollectionPoint.fromJson(Map<String, dynamic> json) {
    final rawId =
        json['id'] ?? json['pk'] ?? json['collection_point'] ?? json['dropoff'];
    return CollectionPoint(
      id: rawId?.toString() ?? '',
      name:
          (json['name'] ??
                  json['title'] ??
                  json['nama'] ??
                  json['point_name'] ??
                  '')
              .toString(),
      address: _nullableString(
        json['address'] ?? json['alamat'] ?? json['address_text'],
      ),
      latitude: _toDouble(json['latitude'] ?? json['lat']),
      longitude: _toDouble(json['longitude'] ?? json['lon'] ?? json['lng']),
      operatingHours: _nullableString(
        json['operating_hours'] ??
            json['jam_operasional'] ??
            json['opening_hours'],
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (address != null) 'address': address,
    if (latitude != null) 'latitude': latitude,
    if (longitude != null) 'longitude': longitude,
    if (operatingHours != null) 'operating_hours': operatingHours,
  };
}

double? _toDouble(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

String? _nullableString(Object? value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}
