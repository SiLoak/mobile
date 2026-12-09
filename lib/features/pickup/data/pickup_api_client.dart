import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:siloak_mobile/core/config.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_request.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_detail.dart';

class PickupApiException implements Exception {
  const PickupApiException(this.message, {this.statusCode});
  
  final String message;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

class PickupApiClient {
  PickupApiClient({
    http.Client? client,
    Uri? baseUri,
    AuthSessionStore? store,
  }) : _client = client ?? http.Client(),
       _baseUri = baseUri ?? kBaseUri,
       _store = store ?? const AuthSessionStore();

  static const String _pickupApiPath = '/api/v1/pickup';

  static const Duration _timeout = Duration(seconds: 20);

  final http.Client _client;
  final Uri _baseUri;
  final AuthSessionStore _store;

  void close() {
    _client.close();
  }

  Uri _uri(String path, {Map<String, String>? queryParameters}) {
    final base = _baseUri.toString().replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$base$_pickupApiPath$path').replace(queryParameters: queryParameters);
  }

  Map<String, String> _headers(String token, {bool json = false}) => {
    'Accept': 'application/json',
    if (json) 'Content-Type': 'application/json',
    'Authorization': 'Bearer $token',
  };

  Future<List<PickupRequest>> getGiverPickups() async {
    final token = await _requireToken();
    final response = await _client
      .get(_uri('/'), headers: _headers(token))
      .timeout(_timeout);

    await _ensureSuccess(response, 'Gagal memuat data pickup.');

    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    return decoded.map((item) => PickupRequest.fromJson(item as Map<String, dynamic>)).toList();
  }

  Future<PickupOptions> getPickupOptions() async {
    final token = await _requireToken();
    final response = await _client
      .get(_uri('/options/'), headers: _headers(token))
      .timeout(_timeout);

    await _ensureSuccess(response, 'Gagal memuat pilihan pickup.');

    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return PickupOptions.fromJson(decoded);
  }

  Future<PickupDetail> createPickup({
    required String pickupAddress,
    String addressDetail = '',
    String contactPhone = '',
    required DateTime scheduledDate,
    required String timeSlot,
    required String incentiveAllocation,
    required Map<int, double> items,
    double? latitude,
    double? longitude,
  }) async {
    final token = await _requireToken();
    final date = '${scheduledDate.year.toString().padLeft(4, '0')}-'
      '${scheduledDate.month.toString().padLeft(2, '0')}-'
      '${scheduledDate.day.toString().padLeft(2, '0')}';
    final response = await _client.post(
        _uri('/'),
        headers: _headers(token, json: true),
        body: jsonEncode(<String, dynamic>{
          'pickup_address': pickupAddress,
          'address_detail': addressDetail,
          if (latitude != null && longitude != null) ...{
            'latitude': latitude.toStringAsFixed(6),
            'longitude': longitude.toStringAsFixed(6),
          },
          'contact_phone': contactPhone,
          'scheduled_date': date,
          'time_slot': timeSlot,
          'incentive_allocation': incentiveAllocation,
          'items': [
            for (final entry in items.entries)
              {
                'waste_type': entry.key,
                'estimated_weight': entry.value.toStringAsFixed(2),
              },
          ],
        }),
      ).timeout(_timeout);

    await _ensureSuccess(response, 'Gagal membuat permintaan pickup.');

    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return PickupDetail.fromJson(decoded);
  }

  Future<List<PickupRequest>> getMyPickups() => _getCollectorPickups('mine');

  Future<List<PickupRequest>> getAvailablePickups() => _getCollectorPickups('available');

  Future<List<PickupRequest>> _getCollectorPickups(String scope) async {
    final token = await _requireToken();
    final response = await _client.get(
      _uri('/collector/', queryParameters: {'scope': scope}),
      headers: _headers(token),
    ).timeout(_timeout);

    await _ensureSuccess(response, 'Gagal memuat data pickup.');

    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    return decoded.map((item) => PickupRequest.fromJson(item as Map<String, dynamic>)).toList();
  }

  Future<void> acceptPickup(String pickupId) async {
    final token = await _requireToken();
    final response = await _client.post(
      _uri('/$pickupId/accept/'),
      headers: _headers(token, json: true),
      body: jsonEncode(<String, dynamic>{}),
    ).timeout(_timeout);

    await _ensureSuccess(response, 'Gagal menerima pickup.');
  }

  Future<PickupDetail> getPickupDetail(String pickupId) async {
    final token = await _requireToken();
    final response = await _client.get(
      _uri('/$pickupId/'),
      headers: _headers(token)
    ).timeout(_timeout);

    await _ensureSuccess(response, 'Gagal memuat detail pickup.');

    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return PickupDetail.fromJson(decoded);
  }

  Future<void> updatePickupStatus(
    String pickupId, {
    required String status,
    String note = '',
  }) async {
    final token = await _requireToken();
    final response = await _client.post(
      _uri('/$pickupId/status/'),
      headers: _headers(token, json: true),
      body: jsonEncode(<String, dynamic>{'status': status, 'note': note}),
    ).timeout(_timeout);

    await _ensureSuccess(response, 'Gagal memperbarui status pickup.');
  }

  Future<void> submitWeighing(
    String pickupId, {
    required Map<int, double> weights,
  }) async {
    final token = await _requireToken();
    final response = await _client.post(
      _uri('/$pickupId/weighing/'),
      headers: _headers(token, json: true),
      body: jsonEncode(<String, dynamic>{
        'items': [
          for (final entry in weights.entries)
            {
              'id': entry.key,
              'actual_weight': entry.value.toStringAsFixed(2),
            },
        ],
      }),
    ).timeout(_timeout);

    await _ensureSuccess(response, 'Gagal menyimpan hasil timbang.');
  }

  Future<void> cancelPickup(String pickupId, {String reason = ''}) async {
    final token = await _requireToken();
    final response = await _client.post(
      _uri('/$pickupId/cancel/'),
      headers: _headers(token, json: true),
      body: jsonEncode(<String, dynamic>{'reason': reason}),
    ).timeout(_timeout);

    await _ensureSuccess(response, 'Gagal membatalkan pickup.');
  }

  Future<String> _requireToken() async {
    final token = await _store.getToken();
    if (token == null || token.isEmpty) {
      throw const PickupApiException(
        'Sesi berakhir. Silakan masuk lagi.',
        statusCode: 401,
      );
    }
    return token;
  }

  Future<void> _ensureSuccess(http.Response response, String fallback) async {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    final body = utf8.decode(response.bodyBytes, allowMalformed: true);

    if (response.statusCode == 401) {
      await _store.clearToken();
      throw PickupApiException(
        _extractErrorMessage(body, 'Sesi berakhir. Silakan masuk lagi.'),
        statusCode: 401,
      );
    }

    throw PickupApiException(
      _extractErrorMessage(body, fallback),
      statusCode: response.statusCode,
    );
  }

  String _extractErrorMessage(String body, String fallback) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is String && detail.trim().isNotEmpty) {
          return detail.trim();
        }
        final extracted = _flattenErrors(decoded['errors']) ?? _flattenErrors(decoded);
        if (extracted != null) {
          return extracted;
        }
      }
    } catch (_) {}
    return fallback;
  }

  String? _flattenErrors(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    if (value is List) {
      final parts = value
        .map(_flattenErrors)
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .toList();
      if (parts.isNotEmpty) {
        return parts.join(', ');
      }
    }
    if (value is Map) {
      final parts = value.values
          .map(_flattenErrors)
          .whereType<String>()
          .where((s) => s.isNotEmpty)
          .toList();
      if (parts.isNotEmpty) {
        return parts.join(', ');
      }
    }
    return null;
  }
}