import '../network/api_exceptions.dart';
import '../network/connection_error_text.dart';
import 'net_status.dart';

/// A request that got no answer from Gym 360, and [net]: what was found to be in the way. It keeps the
/// code and status of the failure itself, so whoever asks "may the server have done it anyway?" goes on
/// asking those.
class UnreachableException extends ApiException {
  final NetStatus net;

  UnreachableException(this.net, {String? errorCode, int? statusCode})
      : super(
          message: ConnectionErrorText.ofNet(net, isArabic: false) ?? ConnectionErrorText.offline(isArabic: false),
          errorCode: errorCode ?? ConnectionErrorText.networkCode,
          statusCode: statusCode,
        );
}
