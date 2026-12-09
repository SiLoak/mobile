import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:siloak_mobile/core/config.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/wallet/domain/wallet_models.dart';

typedef _Headers = Map<String, String>;

class WalletApiException implements Exception {
  const WalletApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class WalletApiClient {
  WalletApiClient({
    http.Client? client,
    Uri? baseUri,
    AuthSessionStore? store,
    this.requestTimeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client(),
       _baseUri = baseUri ?? kBaseUri,
       _store = store ?? const AuthSessionStore();
  static const String walletPath = '/api/v1/wallet/';
  static const String withdrawalsPath = '/api/v1/wallet/withdrawals/';
  static const String donationsPath = '/api/v1/wallet/donations/';

  final http.Client _client;
  final Uri _baseUri;
  final AuthSessionStore _store;
  final Duration requestTimeout;

  void close() {
    _client.close();
  }

  Uri _uri(String path) {
    final base = _baseUri.toString().replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$base$path');
  }

  Future<_Headers> _headers({bool jsonBody = false}) async {
    final token = await _store.getToken();
    return {
      'Accept': 'application/json',
      if (jsonBody) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<http.Response> _perform(Future<http.Response> Function() send) async {
    try {
      return await send().timeout(requestTimeout);
    } on TimeoutException {
      throw const WalletApiException(
        'Permintaan ke server melewati batas waktu. Coba lagi.',
      );
    } on http.ClientException {
      throw const WalletApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet.',
      );
    } on SocketException {
      throw const WalletApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet.',
      );
    }
  }

  Future<WalletSummary> fetchSummary() async {
    final headers = await _headers();
    final response = await _perform(
      () => _client.get(_uri(walletPath), headers: headers),
    );

    final data = _decodeJsonMap(
      response,
      fallbackError: 'Gagal memuat data dompet.',
    );

    if (response.statusCode == 200) {
      return WalletSummary.fromJson(data);
    }

    throw WalletApiException(
      _extractError(data, 'Gagal memuat data dompet.'),
      statusCode: response.statusCode,
    );
  }

  Future<String> updateIncentivePreference(String defaultIncentive) async {
    final headers = await _headers(jsonBody: true);
    final response = await _perform(
      () => _client.patch(
        _uri(walletPath),
        headers: headers,
        body: jsonEncode({'default_incentive': defaultIncentive}),
      ),
    );

    final data = _decodeJsonMap(
      response,
      fallbackError: 'Gagal menyimpan pilihan insentif.',
    );

    if (response.statusCode == 200) {
      return (data['default_incentive'] as String?) ?? defaultIncentive;
    }

    throw WalletApiException(
      _extractError(data, 'Gagal menyimpan pilihan insentif.'),
      statusCode: response.statusCode,
    );
  }

  Future<void> submitDonation({
    required int amount,
    String message = '',
  }) async {
    final headers = await _headers(jsonBody: true);
    final response = await _perform(
      () => _client.post(
        _uri(donationsPath),
        headers: headers,
        body: jsonEncode({'amount': amount, 'message': message.trim()}),
      ),
    );

    final data = _decodeJsonMap(
      response,
      fallbackError: 'Gagal memproses donasi.',
    );

    if (response.statusCode == 201) {
      return;
    }

    throw WalletApiException(
      _extractError(data, 'Gagal memproses donasi.'),
      statusCode: response.statusCode,
    );
  }

  Future<void> submitWithdrawal({
    required String destinationType,
    required String destinationName,
    required String accountNumber,
    required String accountHolder,
    required int amount,
  }) async {
    final headers = await _headers(jsonBody: true);
    final response = await _perform(
      () => _client.post(
        _uri(withdrawalsPath),
        headers: headers,
        body: jsonEncode({
          'destination_type': destinationType,
          'destination_name': destinationName,
          'account_number': accountNumber.trim(),
          'account_holder': accountHolder.trim(),
          'amount': amount,
        }),
      ),
    );

    final data = _decodeJsonMap(
      response,
      fallbackError: 'Gagal mengajukan penarikan saldo.',
    );

    if (response.statusCode == 201) {
      return;
    }

    throw WalletApiException(
      _extractError(data, 'Gagal mengajukan penarikan saldo.'),
      statusCode: response.statusCode,
    );
  }

  Map<String, dynamic> _decodeJsonMap(
    http.Response response, {
    required String fallbackError,
  }) {
    final trimmed = response.body.trimLeft();

    if (trimmed.startsWith('<!DOCTYPE') ||
        trimmed.startsWith('<html') ||
        (response.statusCode == 401 || response.statusCode == 403)) {
      throw WalletApiException(
        'Sesi login tidak valid. Silakan masuk kembali.',
        statusCode: response.statusCode,
      );
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {}

    throw WalletApiException(fallbackError, statusCode: response.statusCode);
  }

  String _extractError(Map<String, dynamic> data, String fallback) {
    for (final key in const ['error', 'detail', 'message']) {
      final value = data[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }

    final flattened = _flattenErrors(data['errors'] ?? data);
    if (flattened != null && flattened.isNotEmpty) {
      return flattened;
    }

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
          .where((e) => e.isNotEmpty)
          .toList();
      return parts.isEmpty ? null : parts.join(', ');
    }
    if (value is Map) {
      final parts = value.values
          .map(_flattenErrors)
          .whereType<String>()
          .where((e) => e.isNotEmpty)
          .toList();
      return parts.isEmpty ? null : parts.join(', ');
    }
    return null;
  }
}
