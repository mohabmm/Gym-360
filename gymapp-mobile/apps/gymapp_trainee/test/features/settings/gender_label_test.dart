import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainee/features/settings/presentation/screens/settings_screen.dart';

void main() {
  test('the profile shows the gender in Arabic on an Arabic screen, and a dash when unset', () {
    expect(['Male', 'female', null, ''].map((g) => genderLabel(g, true)), ['ذكر', 'أنثى', '—', '—']);
  });

  test('an unknown value is shown as it came', () {
    expect(genderLabel('Other', true), 'Other');
  });
}
