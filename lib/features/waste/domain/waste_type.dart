class WasteType {
  const WasteType({
    required this.id,
    required this.name,
    this.category,
    this.description,
    this.pricePerKg,
  });

  final String id;
  final String name;
  final String? category;
  final String? description;
  final double? pricePerKg;

  factory WasteType.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'] ?? json['pk'] ?? json['waste_type'];
    return WasteType(
      id: rawId?.toString() ?? '',
      name:
          (json['name'] ??
                  json['waste_type_name'] ??
                  json['jenis_sampah'] ??
                  '')
              .toString(),
      category: _nullableString(
        json['category'] ??
            json['waste_category'] ??
            json['kategori'] ??
            json['kategori_sampah'],
      ),
      description: _nullableString(json['description'] ?? json['deskripsi']),
      pricePerKg: _toDouble(
        json['rate_per_kg'] ??
            json['price_per_kg'] ??
            json['pricePerKg'] ??
            json['incentive_per_kg'] ??
            json['nilai_per_kg'],
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (category != null) 'category': category,
    if (description != null) 'description': description,
    if (pricePerKg != null) 'rate_per_kg': pricePerKg,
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
