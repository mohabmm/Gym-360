/// Resolves the API base URL for the current build/runtime.
///
/// Priority:
///   1. `--dart-define=API_BASE_URL=...` (always wins if non-empty).
///   2. Default: staging.
class ApiBaseUrl {
  ApiBaseUrl._();

  static const String _override =
      String.fromEnvironment('API_BASE_URL', defaultValue: '');

  static const String _default = 'https://staging-api.gym-365.com';

  static String resolve() {
    if (_override.isNotEmpty) return _override;
    return _default;
  }
}

/// Where a file of the API is loaded from: the API gives its own files as a path (`/media/…`,
/// `/api/v1/identity/photos/…`), anything else is already a whole address. Null when there is none.
String? apiFileUrl(String? url, {String? baseUrl}) {
  if (url == null || url.trim().isEmpty) return null;
  if (url.startsWith('http://') || url.startsWith('https://')) return url;
  final base = (baseUrl ?? ApiBaseUrl.resolve()).replaceAll(RegExp(r'/+$'), '');
  return '$base${url.startsWith('/') ? '' : '/'}$url';
}
