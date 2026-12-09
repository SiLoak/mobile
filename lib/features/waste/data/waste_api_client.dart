import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:siloak_mobile/core/config.dart';
import 'package:siloak_mobile/features/auth/data/auth_session_store.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_contract.dart';
import 'package:siloak_mobile/features/waste/domain/collection_point.dart';
import 'package:siloak_mobile/features/waste/domain/submission.dart';
import 'package:siloak_mobile/features/waste/domain/submission_draft.dart';
import 'package:siloak_mobile/features/waste/domain/waste_type.dart';

class WasteApiException implements Exception {
  const WasteApiException(this.message, {this.statusCode, this.cause});

  final String message;
  final int? statusCode;
  final Object? cause;

  @override
  String toString() => message;
}

class WasteApiPage<T> {
  const WasteApiPage({
    required this.results,
    this.count,
    this.next,
    this.previous,
  });

  final List<T> results;
  final int? count;
  final String? next;
  final String? previous;
}

class WasteApiClient {
  WasteApiClient({
    http.Client? client,
    Uri? baseUri,
    AuthSessionStore? store,
    this.collectionPointsPath = WasteApiContract.collectionPointsPath,
    this.requestTimeout = const Duration(seconds: 30),
  }) : _client = client ?? http.Client(),
       _baseUri = baseUri ?? kBaseUri,
       _store = store ?? const AuthSessionStore();

  final http.Client _client;
  final Uri _baseUri;
  final AuthSessionStore _store;
  final String collectionPointsPath;
  final Duration requestTimeout;

  void close() {
    _client.close();
  }

  Future<WasteApiPage<WasteType>> getWasteTypes({int? page}) async {
    final response = await _request(
      'GET',
      _withPage(WasteApiContract.wasteTypesPath, page),
    );
    _expectStatus(response, const {
      200,
    }, fallback: 'Gagal memuat jenis sampah.');
    return _parsePage(response.body, WasteType.fromJson, const [
      'results',
      'waste_types',
      'types',
    ]);
  }

  Future<WasteType> getWasteType(String id) async {
    final response = await _request(
      'GET',
      _resourcePath(WasteApiContract.wasteTypesPath, id),
    );
    _expectStatus(response, const {
      200,
    }, fallback: 'Gagal memuat detail jenis sampah.');
    return WasteType.fromJson(_parseObject(response.body));
  }

  Future<WasteApiPage<Submission>> getSubmissions({int? page}) async {
    final response = await _request(
      'GET',
      _withPage(WasteApiContract.submissionsPath, page),
    );
    _expectStatus(response, const {
      200,
    }, fallback: 'Gagal memuat daftar setoran.');
    return _parsePage(response.body, Submission.fromJson, const [
      'results',
      'submissions',
    ]);
  }

  Future<Submission?> createSubmission(SubmissionDraft draft) async {
    final response = await _request(
      'POST',
      WasteApiContract.submissionsPath,
      body: jsonEncode(draft.toJson()),
    );
    _expectStatus(response, const {
      200,
      201,
      202,
      204,
    }, fallback: 'Gagal membuat pengajuan setoran.');
    if (response.body.trim().isEmpty) return null;
    return Submission.fromJson(_parseObject(response.body));
  }

  Future<Submission> getSubmission(String id) async {
    final response = await _request(
      'GET',
      _resourcePath(WasteApiContract.submissionsPath, id),
    );
    _expectStatus(response, const {
      200,
    }, fallback: 'Gagal memuat detail setoran.');
    return Submission.fromJson(_parseObject(response.body));
  }

  Future<Submission> updateSubmission(String id, SubmissionDraft draft) async {
    final response = await _request(
      'PATCH',
      _resourcePath(WasteApiContract.submissionsPath, id),
      body: jsonEncode(draft.toJson()),
    );
    _expectStatus(response, const {
      200,
    }, fallback: 'Gagal memperbarui pengajuan setoran.');
    return Submission.fromJson(_parseObject(response.body));
  }

  Future<void> cancelSubmission(String id) async {
    final response = await _request(
      'DELETE',
      _resourcePath(WasteApiContract.submissionsPath, id),
    );
    _expectStatus(response, const {
      200,
      202,
      204,
    }, fallback: 'Gagal membatalkan pengajuan setoran.');
  }

  Future<WasteApiPage<Submission>> getSubmissionHistory({int? page}) async {
    final response = await _request(
      'GET',
      _withPage(WasteApiContract.submissionHistoryPath, page),
    );
    _expectStatus(response, const {
      200,
    }, fallback: 'Gagal memuat riwayat setoran.');
    return _parsePage(response.body, Submission.fromJson, const [
      'results',
      'submissions',
    ]);
  }

  Future<WasteApiPage<CollectionPoint>> getCollectionPoints({int? page}) async {
    final response = await _request(
      'GET',
      _withPage(collectionPointsPath, page),
    );
    _expectStatus(response, const {
      200,
    }, fallback: 'Gagal memuat titik pengumpulan.');
    return _parsePage(response.body, CollectionPoint.fromJson, const [
      'results',
      'collection_points',
      'points',
      'locations',
    ]);
  }

  Future<http.Response> _request(
    String method,
    String path, {
    String? body,
  }) async {
    final token = await _store.getToken();
    if (token == null || token.trim().isEmpty) {
      throw const WasteApiException(
        'Sesi masuk tidak ditemukan. Silakan masuk kembali.',
      );
    }

    final headers = <String, String>{
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
      if (body != null) 'Content-Type': 'application/json',
    };

    try {
      final request = http.Request(method, _uri(path))..headers.addAll(headers);
      if (body != null) request.body = body;
      final streamed = await _client.send(request).timeout(requestTimeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(requestTimeout);
      if (response.statusCode >= 400 && response.body.contains(token)) {
        return http.Response(
          response.body.replaceAll(token, '[redacted]'),
          response.statusCode,
          headers: response.headers,
          request: response.request,
        );
      }
      return response;
    } on TimeoutException catch (error) {
      throw WasteApiException(
        'Permintaan ke server melewati batas waktu. Coba lagi.',
        cause: error,
      );
    } on http.ClientException catch (error) {
      throw WasteApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet.',
        cause: error,
      );
    } on SocketException catch (error) {
      throw WasteApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet.',
        cause: error,
      );
    }
  }

  Uri _uri(String path) {
    final base = _baseUri.toString().replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$base$path');
  }

  String _resourcePath(String basePath, String id) =>
      '$basePath${Uri.encodeComponent(id)}/';

  String _withPage(String path, int? page) {
    if (page == null) return path;
    return Uri.parse(path)
        .replace(queryParameters: {'page': '$page'})
        .toString();
  }

  void _expectStatus(
    http.Response response,
    Set<int> accepted, {
    required String fallback,
  }) {
    if (accepted.contains(response.statusCode)) return;

    final message = switch (response.statusCode) {
      400 => _errorMessage(response.body, 'Data pengajuan tidak valid.'),
      401 => 'Sesi masuk telah berakhir. Silakan masuk kembali.',
      403 => 'Kamu tidak memiliki izin untuk melakukan tindakan ini.',
      404 => 'Data yang diminta tidak ditemukan.',
      409 => _errorMessage(
        response.body,
        'Data bertentangan dengan status terbaru.',
      ),
      >= 500 => 'Server sedang bermasalah. Coba lagi nanti.',
      _ => _errorMessage(response.body, fallback),
    };
    throw WasteApiException(message, statusCode: response.statusCode);
  }

  WasteApiPage<T> _parsePage<T>(
    String body,
    T Function(Map<String, dynamic>) fromJson,
    List<String> collectionKeys,
  ) {
    final decoded = _decode(body);
    Object? rawResults = decoded;
    int? count;
    String? next;
    String? previous;

    if (decoded is Map) {
      Map envelope = decoded;
      for (var depth = 0; depth < 2; depth++) {
        count ??= _toInt(envelope['count']);
        next ??= _nullableString(envelope['next']);
        previous ??= _nullableString(envelope['previous']);

        String? collectionKey;
        for (final key in collectionKeys) {
          if (envelope.containsKey(key)) {
            collectionKey = key;
            break;
          }
        }
        if (collectionKey != null) {
          rawResults = envelope[collectionKey];
          break;
        }

        rawResults = envelope['data'];
        if (rawResults is List) break;
        if (rawResults is Map) {
          envelope = rawResults;
        } else {
          break;
        }
      }
    }

    if (rawResults is! List) {
      throw const WasteApiException('Format daftar dari server tidak sesuai.');
    }

    try {
      final results = rawResults
          .map((item) {
            if (item is! Map) {
              throw const FormatException('Item daftar bukan objek JSON.');
            }
            return fromJson(Map<String, dynamic>.from(item));
          })
          .toList(growable: false);
      return WasteApiPage<T>(
        results: results,
        count: count ?? results.length,
        next: next,
        previous: previous,
      );
    } on FormatException catch (error) {
      throw WasteApiException(
        'Format data dari server tidak sesuai.',
        cause: error,
      );
    } on TypeError catch (error) {
      throw WasteApiException(
        'Format data dari server tidak sesuai.',
        cause: error,
      );
    }
  }

  Map<String, dynamic> _parseObject(String body) {
    final decoded = _decode(body);
    Object? object = decoded;
    if (decoded is Map<String, dynamic> && decoded['data'] is Map) {
      object = decoded['data'];
    }
    if (object is! Map) {
      throw const WasteApiException('Format data dari server tidak sesuai.');
    }
    return Map<String, dynamic>.from(object);
  }

  Object? _decode(String body) {
    if (body.trim().isEmpty) {
      throw const WasteApiException('Server mengirim respons kosong.');
    }
    try {
      return jsonDecode(body);
    } on FormatException catch (error) {
      throw WasteApiException(
        'Format respons server tidak valid.',
        cause: error,
      );
    }
  }

  String _errorMessage(String body, String fallback) {
    if (body.trim().isEmpty) return fallback;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final detail = _flattenError(decoded['detail']);
        if (detail != null) return detail;
        final errors = _flattenError(decoded['errors'] ?? decoded);
        if (errors != null) return errors;
      }
    } on FormatException {
      return fallback;
    }
    return fallback;
  }

  String? _flattenError(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    if (value is List) {
      final messages = value.map(_flattenError).whereType<String>().toList();
      return messages.isEmpty ? null : messages.join(', ');
    }
    if (value is Map) {
      final messages = value.values
          .map(_flattenError)
          .whereType<String>()
          .toList();
      return messages.isEmpty ? null : messages.join(', ');
    }
    return null;
  }
}

int? _toInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return value == null ? null : int.tryParse(value.toString());
}

String? _nullableString(Object? value) {
  if (value == null) return null;
  return value.toString();
}
