import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  test('desk package names read in Arabic', () {
    expect(packageDisplayName('Free: 3 sessions', true), 'باقة مجانية: 3 حصص');
    expect(packageDisplayName('Custom: 5 sessions', true), 'باقة 5 حصص');
    expect(packageDisplayName('Trial: 2 free sessions', true), 'تجربة مجانية: حصتين');
    expect(packageDisplayName('Gold 12', true), 'Gold 12');
    expect(packageDisplayName(null, true), 'باقة');
    expect(packageDisplayName('Free: 3 sessions', false), 'Free: 3 sessions');
  });

  test('a name that only says the size reads in Arabic; a real name stays as typed', () {
    final shown = ['Sessions 10', '10 sessions', '12 PT Sessions', 'sessions 1', 'Gold Sessions 10', 'باقة رمضان']
        .map((name) => packageDisplayName(name, true));
    expect(shown, ['باقة 10 حصص', 'باقة 10 حصص', 'باقة 12 حصة', 'باقة حصة واحدة', 'Gold Sessions 10', 'باقة رمضان']);
    expect(packageDisplayName('Sessions 10', false), 'Sessions 10');
  });
}
