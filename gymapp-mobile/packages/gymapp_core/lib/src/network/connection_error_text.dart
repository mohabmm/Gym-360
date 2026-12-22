import 'api_exceptions.dart';

/// The one place that words a connection problem (the server is slow, or cannot be reached)
/// for the person using the app: short, in their language, and never with the API host in it.
///
/// The network layer builds its messages in English because it has no locale; screens ask
/// here for the text to show ([of] for a caught error, [fromText] for its `toString()`).
class ConnectionErrorText {
  const ConnectionErrorText._();

  static const String timeoutCode = 'TIMEOUT';
  static const String networkCode = 'NETWORK_ERROR';

  static const String _timeoutEn = 'The server is taking too long to respond. Please try again.';
  static const String _offlineEn = 'Could not reach the server. Check your internet connection and try again.';

  static String timeout({required bool isArabic}) => isArabic ? 'السيرفر اتأخر في الرد. جرّب تاني.' : _timeoutEn;

  static String offline({required bool isArabic}) =>
      isArabic ? 'مش قادرين نوصل للسيرفر. اتأكد من النت وجرّب تاني.' : _offlineEn;

  /// The wording for [error] when it is a timeout or a failed connection; null for anything else.
  static String? of(Object? error, {required bool isArabic}) {
    if (error is! ApiException) return null;
    if (error.errorCode == timeoutCode) return timeout(isArabic: isArabic);
    if (error.errorCode == networkCode) return offline(isArabic: isArabic);
    return null;
  }

  /// Same, for an error that already became text (`e.toString()` or `e.message`).
  static String? fromText(String raw, {required bool isArabic}) {
    final text = raw.toLowerCase();
    if (_timeoutMarkers.any(text.contains)) return timeout(isArabic: isArabic);
    if (_offlineMarkers.any(text.contains)) return offline(isArabic: isArabic);
    return null;
  }

  static const _timeoutMarkers = ['the server is taking too long to respond', 'connection timeout', 'receive timeout'];

  static const _offlineMarkers = [
    'could not reach the server',
    'network request failed',
    'connection errored',
    'failed host lookup',
    'socketexception',
    'xmlhttprequest',
    'connection refused',
  ];
}
