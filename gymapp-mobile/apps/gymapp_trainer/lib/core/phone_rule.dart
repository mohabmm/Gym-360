import 'package:gymapp_core/gymapp_core.dart';

final _notPhone = RegExp(r'[^0-9+]');

/// An Egyptian mobile with or without its first zero, or a whole international number.
final _phone = RegExp(r'^(01\d{9}|1\d{9}|(\+|00)[1-9]\d{7,14}|[2-9]\d{7,14})$');

/// Whether the server takes [typed] as a phone number, spaces and an Arabic keyboard's digits
/// allowed. It answers a wrong one for the whole form, without saying which field it is.
bool isPhoneNumber(String typed) => _phone.hasMatch(normalizeNumber(typed).replaceAll(_notPhone, ''));
