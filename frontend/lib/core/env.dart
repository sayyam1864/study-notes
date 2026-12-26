import 'package:flutter/foundation.dart';

/// Where the Flask API lives.
///
/// * `--dart-define=API_BASE_URL=https://...` always wins.
/// * Release web builds (Vercel) call the API on the same origin: `/api`.
/// * Debug builds talk to the local Flask server on port 5000.
class Env {
  static const _override = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_override.isNotEmpty) return _trim(_override);
    if (kIsWeb && kReleaseMode) return '${Uri.base.origin}/api';
    return 'http://localhost:5000/api';
  }

  /// Origin used to resolve relative URLs returned by the API (e.g. `/api/files/3`).
  static String get apiOrigin {
    final uri = Uri.parse(apiBaseUrl);
    return uri.hasAuthority ? uri.origin : Uri.base.origin;
  }

  static String _trim(String url) => url.endsWith('/') ? url.substring(0, url.length - 1) : url;
}
