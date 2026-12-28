import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainee/features/settings/presentation/screens/settings_screen.dart';

void main() {
  test('the profile names a gender only when somebody chose it', () {
    expect(['female', 'Male', null, ''].map((g) => genderLabel(g, true)), ['أنثى', null, null, null]);
  });

  test('an unknown value is shown as it came', () {
    expect(genderLabel('Other', true), 'Other');
  });
}
