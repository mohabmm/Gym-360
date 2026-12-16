import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/revenue/presentation/screens/client_packages_screen.dart';

void main() {
  test('desk package names read in Arabic', () {
    expect(packageDisplayName('Free: 3 sessions', true), 'مجانية: 3 جلسات');
    expect(packageDisplayName('Custom: 5 sessions', true), 'مخصصة: 5 جلسات');
    expect(packageDisplayName('Trial: 2 free sessions', true), 'تجريبية: 2 جلسات مجانية');
    expect(packageDisplayName('Gold 12', true), 'Gold 12');
    expect(packageDisplayName(null, true), 'باقة');
    expect(packageDisplayName('Free: 3 sessions', false), 'Free: 3 sessions');
  });
}
