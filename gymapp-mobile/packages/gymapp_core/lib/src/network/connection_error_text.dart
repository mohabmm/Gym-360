import '../net/net_status.dart';
import '../net/unreachable_exception.dart';
import 'api_exceptions.dart';

/// The one place that words a connection problem (the server is slow, cannot be reached, or
/// is down behind its proxy) for the person using the app: short, in their language, and
/// never with the API host or a proxy's error page in it.
///
/// The network layer builds its messages in English because it has no locale; screens ask
/// here for the text to show ([of] for a caught error, [fromText] for its `toString()`).
class ConnectionErrorText {
  const ConnectionErrorText._();

  static const String timeoutCode = 'TIMEOUT';
  static const String networkCode = 'NETWORK_ERROR';

  /// A 5xx that did not come from the API itself: the proxy in front of it answered with its
  /// own page ("502 Bad Gateway") while the server was down or restarting.
  static const String unavailableCode = 'SERVER_UNAVAILABLE';

  static const String _timeoutEn = 'The server is taking too long to respond. Please try again.';
  static const String _offlineEn = 'Could not reach the server. Check your internet connection and try again.';
  static const String _noInternetEn = 'No internet. Connect and try again.';
  static const String _unavailableEn = 'The server has a problem right now. Please try again shortly.';

  static String timeout({required bool isArabic}) => isArabic ? 'السيرفر اتأخر في الرد. جرّب تاني.' : _timeoutEn;

  static String offline({required bool isArabic}) =>
      isArabic ? 'مش قادرين نوصل للسيرفر. اتأكد من النت وجرّب تاني.' : _offlineEn;

  static String unavailable({required bool isArabic}) =>
      isArabic ? 'السيرفر فيه مشكلة دلوقتي. جرّب تاني كمان شوية.' : _unavailableEn;

  static String noInternet({required bool isArabic}) => isArabic ? 'مفيش نت. جرّب تاني لما يرجع.' : _noInternetEn;

  /// What was found to be in the way of a request; null when nothing was.
  static String? ofNet(NetStatus net, {required bool isArabic}) => switch (net) {
        NetStatus.online => null,
        NetStatus.noNetwork || NetStatus.noInternet => noInternet(isArabic: isArabic),
        NetStatus.serverDown => unavailable(isArabic: isArabic),
      };

  /// The wording for [error] when it is a timeout, a failed connection or a server that is
  /// down; null for anything else.
  static String? of(Object? error, {required bool isArabic}) {
    if (error is! ApiException) return null;
    if (error is UnreachableException) return ofNet(error.net, isArabic: isArabic);
    return switch (error.errorCode) {
      timeoutCode => timeout(isArabic: isArabic),
      networkCode => offline(isArabic: isArabic),
      unavailableCode => unavailable(isArabic: isArabic),
      _ => null,
    };
  }

  /// Same, for an error that already became text (`e.toString()` or `e.message`).
  static String? fromText(String raw, {required bool isArabic}) {
    final text = raw.toLowerCase();
    if (text.contains(_noInternetMarker)) return noInternet(isArabic: isArabic);
    if (_timeoutMarkers.any(text.contains)) return timeout(isArabic: isArabic);
    if (_offlineMarkers.any(text.contains)) return offline(isArabic: isArabic);
    if (text.contains(_unavailableMarker)) return unavailable(isArabic: isArabic);
    return null;
  }

  static const _timeoutMarkers = ['the server is taking too long to respond', 'connection timeout', 'receive timeout'];

  static const _noInternetMarker = 'no internet. connect and try again';

  static const _unavailableMarker = 'the server has a problem right now';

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
