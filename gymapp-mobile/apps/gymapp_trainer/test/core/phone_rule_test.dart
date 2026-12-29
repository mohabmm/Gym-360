import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/core/phone_rule.dart';

void main() {
  test('a phone number as a coach may write it', () {
    for (final right in ['01012345678', '1012345678', '+201012345678', '00201012345678', '010 1234-5678', '٠١٠١٢٣٤٥٦٧٨', '+966501234567']) {
      expect(isPhoneNumber(right), isTrue, reason: right);
    }
  });

  test('too short, one digit short, one too many, or no number at all', () {
    for (final wrong in ['01012', '0101234567', '010123456789', '02012345678', 'abc', '+20']) {
      expect(isPhoneNumber(wrong), isFalse, reason: wrong);
    }
  });
}
