import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'env.dart';

/// An error the UI can show to the user as-is.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// Thin JSON-over-HTTP client with bearer-token auth.
class ApiClient {
  ApiClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final http.Client _http;
  static const _timeout = Duration(seconds: 30);

  /// Current JWT; set by [AuthProvider].
  String? token;

  /// Called when the server rejects the token (expired / revoked).
  VoidCallback? onUnauthorized;

  Uri _uri(String path, [Map<String, String>? query]) {
    final url = path.startsWith('http') ? path : '${Env.apiBaseUrl}$path';
    final uri = Uri.parse(url);
    return query == null || query.isEmpty ? uri : uri.replace(queryParameters: query);
  }

  /// Resolve a URL the API returned (e.g. `/api/files/3`) to an absolute one.
  Uri resolve(String url) => url.startsWith('http') ? Uri.parse(url) : Uri.parse('${Env.apiOrigin}$url');

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) =>
      _send(() => _http.get(_uri(path, query), headers: _headers));

  Future<Map<String, dynamic>> post(String path, [Object? body]) => _send(() => _http.post(
        _uri(path),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode(body ?? const {}),
      ));

  Future<Map<String, dynamic>> patch(String path, Object body) => _send(() => _http.patch(
        _uri(path),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ));

  Future<Map<String, dynamic>> delete(String path) =>
      _send(() => _http.delete(_uri(path), headers: _headers));

  /// Upload a single file as multipart field `file`.
  Future<Map<String, dynamic>> upload(String path, {required Uint8List bytes, required String filename}) {
    return _send(() async {
      final request = http.MultipartRequest('POST', _uri(path))
        ..headers.addAll(_headers)
        ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
      return http.Response.fromStream(await _http.send(request));
    }, timeout: const Duration(seconds: 90));
  }

  /// Download raw bytes (attachments need the auth header, so they can't be
  /// loaded with a plain `Image.network`).
  Future<Uint8List> getBytes(String url) async {
    final res = await _guard(() => _http.get(resolve(url), headers: _headers));
    if (res.statusCode >= 400) _throwFor(res);
    return res.bodyBytes;
  }

  Future<http.Response> _guard(Future<http.Response> Function() call, {Duration timeout = _timeout}) async {
    try {
      return await call().timeout(timeout);
    } on TimeoutException {
      throw const ApiException('The server took too long to respond. Please try again.');
    } on ApiException {
      rethrow;
    } catch (e) {
      debugPrint('Network error: $e');
      throw const ApiException("Can't reach the server. Check your connection and try again.");
    }
  }

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() call, {Duration timeout = _timeout}) async {
    final res = await _guard(call, timeout: timeout);
    if (res.statusCode >= 400) _throwFor(res);
    if (res.body.isEmpty) return const {};
    try {
      final decoded = jsonDecode(res.body);
      return decoded is Map<String, dynamic> ? decoded : {'data': decoded};
    } on FormatException {
      throw ApiException('Unexpected response from the server.', statusCode: res.statusCode);
    }
  }

  Never _throwFor(http.Response res) {
    String message;
    try {
      final body = jsonDecode(res.body);
      message = (body is Map && body['error'] is String) ? body['error'] as String : _fallback(res.statusCode);
    } catch (_) {
      message = _fallback(res.statusCode);
    }
    if (res.statusCode == 401) onUnauthorized?.call();
    throw ApiException(message, statusCode: res.statusCode);
  }

  static String _fallback(int code) => switch (code) {
        401 => 'Please sign in again.',
        403 => "You don't have access to this.",
        404 => 'Not found.',
        413 => 'That file is too large.',
        >= 500 => 'The server ran into a problem. Please try again.',
        _ => 'Request failed ($code).',
      };
}
