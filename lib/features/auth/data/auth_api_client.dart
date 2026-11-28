import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:siloak_mobile/core/config.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/auth/domain/session_user.dart';

class AuthApiException implements Exception {
  const AuthApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class AuthApiClient {
  AuthApiClient({
    http.Client? client,
    Uri? baseUri,
    AuthSessionStore? store,
  }) : _client = client ?? http.Client(),
       _baseUri = baseUri ?? kBaseUri,
       _store = store ?? const AuthSessionStore();

  final http.Client _client;
  final Uri _baseUri;
  final AuthSessionStore _store;

  void close() {
    _client.close();
  }

  Uri _uri(String path) {
    final base = _baseUri.toString().replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$base$path');
  }

  Future<SessionUser> loginWithIdToken(String idToken) async {
    final response = await _client.post(
      _uri('/auth/api/token/'),
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({'id_token': idToken}),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final token = data['token'] as String;
      final user = SessionUser.fromJson(data['user'] as Map<String, dynamic>);
      await _store.setToken(token);
      return user;
    }

    throw AuthApiException(
      _extractErrorMessage(response.body, 'Gagal masuk.'),
      statusCode: response.statusCode,
    );
  }

  Future<SessionUser?> me() async {
    final token = await _store.getToken();
    if (token == null || token.isEmpty) {
      return null;
    }

    final response = await _client.get(
      _uri('/auth/api/me/'),
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return SessionUser.fromJson(data);
    }

    if (response.statusCode == 401) {
      await _store.clearToken();
      return null;
    }

    throw AuthApiException(
      _extractErrorMessage(response.body, 'Gagal memuat sesi.'),
      statusCode: response.statusCode,
    );
  }

  Future<SessionUser> submitPhone(String phoneNumber) async {
    final token = await _store.getToken();
    final response = await _client.post(
      _uri('/auth/api/phone/'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'phone_number': phoneNumber}),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return SessionUser.fromJson(data);
    }

    throw AuthApiException(
      _extractErrorMessage(response.body, 'Nomor HP tidak valid.'),
      statusCode: response.statusCode,
    );
  }

  Future<SessionUser> updateProfile({
    required String firstName,
    required String lastName,
    required String phoneNumber,
  }) async {
    final token = await _store.getToken();
    final response = await _client.post(
      _uri('/auth/api/profile/'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'first_name': firstName,
        'last_name': lastName,
        'phone_number': phoneNumber,
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return SessionUser.fromJson(data);
    }

    throw AuthApiException(
      _extractErrorMessage(response.body, 'Gagal memperbarui profil.'),
      statusCode: response.statusCode,
    );
  }

  Future<void> logout() async {
    try {
      final token = await _store.getToken();
      if (token != null && token.isNotEmpty) {
        await _client.post(
          _uri('/auth/api/logout/'),
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        );
      }
    } catch (_) {
    } finally {
      try {
        await _store.clearToken();
      } catch (_) {}
    }
  }

  String _extractErrorMessage(String body, String fallback) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is String && detail.trim().isNotEmpty) {
          return detail.trim();
        }
        final errors = decoded['errors'];
        final extracted = _flattenErrors(errors);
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
