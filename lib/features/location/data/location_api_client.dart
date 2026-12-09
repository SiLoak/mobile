import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:siloak_mobile/core/config.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';

class LocationApiException implements Exception {
  const LocationApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Client for the public endpoints under `/location/api/` on the SiLoak server.
class LocationApiClient {
  LocationApiClient({
    http.Client? client,
    Uri? baseUri,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client(),
       _baseUri = baseUri ?? kBaseUri;

  final http.Client _client;
  final Uri _baseUri;

  /// How long to wait for the server before giving up. Address and place
  /// lookups go through OpenStreetMap on the server, so this stays generous.
  final Duration timeout;

  static const _headers = {'Accept': 'application/json'};

  void close() {
    _client.close();
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = _baseUri.toString().replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base$path');
    return query == null || query.isEmpty
        ? uri
        : uri.replace(queryParameters: query);
  }

  Map<String, String> _originQuery(GeoPoint? origin) {
    if (origin == null) {
      return const {};
    }
    return {
      'lat': origin.latitude.toStringAsFixed(6),
      'lng': origin.longitude.toStringAsFixed(6),
    };
  }

  /// Active collection points, optionally filtered by [query] (name or
  /// address), [category], [openNow], and [radiusKm], and measured from
  /// [origin]. With an origin the server sorts the nearest point first unless
  /// [sortByName]; [radiusKm] only applies with an origin. [limit] caps the
  /// number of results, e.g. 1 for just the nearest point.
  Future<PointsResponse> fetchPoints({
    String? query,
    GeoPoint? origin,
    String? category,
    bool openNow = false,
    double? radiusKm,
    bool sortByName = false,
    int? limit,
  }) async {
    final trimmed = query?.trim() ?? '';
    final response = await _get(
      _uri('/location/api/points/', {
        if (trimmed.isNotEmpty) 'q': trimmed,
        ..._originQuery(origin),
        if (origin != null) 'sort': sortByName ? 'name' : 'nearest',
        if (origin != null && radiusKm != null) 'radius': _number(radiusKm),
        if (category != null && category.isNotEmpty) 'category': category,
        if (openNow) 'open_now': '1',
        if (limit != null && limit > 0) 'limit': '$limit',
      }),
      'Gagal memuat titik pengumpulan.',
    );
    return PointsResponse.fromJson(response as Map<String, dynamic>);
  }

  Future<CollectionPoint> fetchPoint(int id, {GeoPoint? origin}) async {
    final response = await _get(
      _uri('/location/api/points/$id/', _originQuery(origin)),
      'Gagal memuat detail titik.',
      notFound: 'Titik pengumpulan tidak ditemukan.',
    );
    return CollectionPoint.fromJson(response as Map<String, dynamic>);
  }

  /// The stored address, or one looked up on OpenStreetMap when it is missing.
  Future<PointAddress> fetchPointAddress(int id) async {
    final response = await _get(
      _uri('/location/api/points/$id/address/'),
      'Alamat tidak dapat dimuat.',
      notFound: 'Titik pengumpulan tidak ditemukan.',
    );
    return PointAddress.fromJson(response as Map<String, dynamic>);
  }

  /// The address of any coordinate, looked up on OpenStreetMap by the server.
  Future<String> reverseGeocode(GeoPoint point) async {
    final response = await _get(
      _uri('/location/api/reverse/', _originQuery(point)),
      'Alamat tidak dapat dimuat dari OpenStreetMap.',
    );
    return ((response as Map<String, dynamic>)['address'] as String? ?? '')
        .trim();
  }

  /// Places in Indonesia matching [query]. The server needs 3–120 characters.
  Future<List<PlaceResult>> geocode(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 3) {
      throw const LocationApiException('Kata kunci minimal 3 karakter.');
    }
    final response = await _get(
      _uri('/location/api/geocode/', {'q': trimmed}),
      'Pencarian lokasi sedang tidak tersedia. Coba lagi nanti.',
    );
    final results =
        (response as Map<String, dynamic>)['results'] as List<dynamic>? ??
        const [];
    return results
        .whereType<Map<String, dynamic>>()
        .map(PlaceResult.fromJson)
        .toList();
  }

  static String _number(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  /// GETs [uri], trying once more when the first attempt times out: the
  /// server can be slow to answer the first request after it has been idle.
  Future<http.Response> _send(Uri uri) async {
    try {
      return await _client.get(uri, headers: _headers).timeout(timeout);
    } on TimeoutException {
      return _client.get(uri, headers: _headers).timeout(timeout);
    }
  }

  Future<Object?> _get(Uri uri, String fallback, {String? notFound}) async {
    final http.Response response;
    try {
      response = await _send(uri);
    } on TimeoutException {
      throw const LocationApiException(
        'Server tidak merespons. Periksa koneksi lalu coba lagi.',
      );
    } catch (_) {
      throw const LocationApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet.',
      );
    }

    if (response.statusCode == 200) {
      try {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        throw LocationApiException(fallback, statusCode: 200);
      }
    }

    if (response.statusCode == 404 && notFound != null) {
      throw LocationApiException(notFound, statusCode: 404);
    }

    throw LocationApiException(
      _extractErrorMessage(response.body, fallback),
      statusCode: response.statusCode,
    );
  }

  String _extractErrorMessage(String body, String fallback) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is String && error.trim().isNotEmpty) {
          return error.trim();
        }
        final errors = decoded['errors'];
        if (errors is Map) {
          for (final value in errors.values) {
            if (value is List && value.isNotEmpty) {
              final first = value.first;
              if (first is Map && first['message'] is String) {
                return first['message'] as String;
              }
              if (first is String) {
                return first;
              }
            }
          }
        }
      }
    } catch (_) {}
    return fallback;
  }
}
