import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/error_text.dart';

void main() {
  group('staffErrorText', () {
    test('translates known backend messages to Arabic', () {
      const error = ApiException(
        message: 'The member is already added to this gym.',
        statusCode: 400,
      );
      expect(
        staffErrorText(error, isArabic: true),
        'العضو مضاف بالفعل الى هذه الصالة.',
      );
      expect(staffErrorText(error, isArabic: false), error.message);
    });

    test('falls back to a status-based Arabic message for generic errors', () {
      const error = ForbiddenException(message: 'Something went wrong.');
      expect(
        staffErrorText(error, isArabic: true),
        'ليس لديك صلاحية لتنفيذ هذا الاجراء.',
      );
    });

    test('a slow or unreachable server reads in Arabic, without the API host', () {
      const offline = ApiException(
        message: 'Could not reach the server. Check your internet connection '
            'or that the API host (https://api.gym.example) is correct.',
        errorCode: 'NETWORK_ERROR',
      );
      const timeout = ApiException(message: 'The server is taking too long to respond.', statusCode: 408, errorCode: 'TIMEOUT');

      expect(staffErrorText(offline, isArabic: true), 'مش قادرين نوصل للسيرفر. اتأكد من النت وجرّب تاني.');
      expect(staffErrorText(timeout, isArabic: true), 'السيرفر اتأخر في الرد. جرّب تاني.');
      expect(staffErrorText(offline, isArabic: false), isNot(contains('gym.example')));
    });

    test('never leaks exception class prefixes', () {
      expect(
        staffErrorText(Exception('العضو غير موجود'), isArabic: true),
        'العضو غير موجود',
      );
      const api = ApiException(message: 'Unmapped detail', statusCode: 422);
      expect(staffErrorText(api, isArabic: true), 'Unmapped detail');
    });
  });
}
