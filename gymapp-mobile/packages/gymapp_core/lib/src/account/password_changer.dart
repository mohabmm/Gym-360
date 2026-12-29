import '../network/api_exceptions.dart';
import '../network/connection_error_text.dart';
import 'password_change.dart';

/// Sends a password change, and settles one whose answer never arrived. The net can drop after the
/// server changed the password: the old one is then refused as wrong, though the person did
/// nothing wrong and the new one already works.
class PasswordChanger {
  final Future<void> Function(PasswordChange) _send;

  /// The new password of a change nobody answered: it may be the one they have now.
  String? _maybeNow;

  PasswordChanger(this._send);

  Future<void> change(PasswordChange change) async {
    try {
      await _send(change);
    } on ApiException catch (e) {
      final maybeNow = _maybeNow;
      if (e.errorCode == ApiException.wrongPasswordCode && maybeNow != null) {
        await _changeFrom(maybeNow, change.next);
      } else {
        if (mayHaveArrived(e)) _maybeNow = change.next;
        rethrow;
      }
    }
    _maybeNow = null;
  }

  /// "Not changed" is the answer hoped for: [next] is their password already.
  Future<void> _changeFrom(String maybeNow, String next) async {
    try {
      await _send(PasswordChange(current: maybeNow, next: next));
    } on ApiException catch (e) {
      if (e.errorCode != ApiException.samePasswordCode) rethrow;
    }
  }

  /// The request may have reached the server although no answer came back.
  static bool mayHaveArrived(Object? error) =>
      error is ApiException &&
      const {ConnectionErrorText.timeoutCode, ConnectionErrorText.networkCode, ConnectionErrorText.unavailableCode}
          .contains(error.errorCode);
}
