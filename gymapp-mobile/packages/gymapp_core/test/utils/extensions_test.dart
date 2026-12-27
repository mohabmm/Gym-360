import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  group('StringExtensions', () {
    test('isPhone - Egyptian', () {
      expect('01012345678'.isPhone, isTrue);
      expect('+201012345678'.isPhone, isTrue);
      expect('123'.isPhone, isFalse);
    });

    test('truncate', () {
      expect('hello world'.truncate(5), 'hello...');
      expect('short'.truncate(20), 'short');
      expect('hello'.truncate(5), 'hello', reason: 'it fits');
    });

    test('initials', () {
      expect('Ahmed Ali'.initials, 'AA');
      expect('Mohamed'.initials, 'M');
      expect('First Middle Last'.initials, 'FL');
    });

    test('initials skip brackets, dots and extra spaces', () {
      expect('  Ahmed   Ali  '.initials, 'AA');
      expect('Ahmed (VIP)'.initials, 'AV');
      expect('Dr. Mona'.initials, 'DM');
      expect('(test)'.initials, 'T');
    });

    test('initials of an empty or marks-only name are empty', () {
      expect(''.initials, '');
      expect('   '.initials, '');
      expect('( - )'.initials, '');
    });

    test('two Arabic initials are kept apart so they do not join', () {
      expect('عضو تجريبي (اختبار)'.initials, 'ع\u200Cا');
      expect('محمد'.initials, 'م');
      expect('أحمد Ali'.initials, 'أA');
    });
  });

  group('DateTimeExtensions', () {
    test('isToday / isTomorrow / isYesterday', () {
      final now = DateTime.now();
      expect(now.isToday, isTrue);
      expect(now.add(const Duration(days: 1)).isTomorrow, isTrue);
      expect(now.subtract(const Duration(days: 1)).isYesterday, isTrue);
    });

    test('the same day number in another month or year is not today, tomorrow or yesterday', () {
      final now = DateTime.now();
      List<DateTime> alike(DateTime d) => [DateTime(d.year - 1, d.month, d.day), DateTime(d.year, d.month == 1 ? 3 : 1, d.day)];

      expect(alike(DateTime(now.year, now.month, now.day)).any((d) => d.isToday), isFalse);
      expect(alike(DateTime(now.year, now.month, now.day + 1)).any((d) => d.isTomorrow), isFalse);
      expect(alike(DateTime(now.year, now.month, now.day - 1)).any((d) => d.isYesterday), isFalse);
    });

    test('a gym week starts on Saturday, also over a new year', () {
      expect([26, 27, 31].map((d) => DateTime(2026, 12, d, 18).startOfWeek).toSet(), {DateTime(2026, 12, 26)});
      expect(DateTime(2027, 1, 1, 9).startOfWeek, DateTime(2026, 12, 26));
      expect(DateTime(2026, 12, 25, 23, 59).startOfWeek, DateTime(2026, 12, 19));
    });

    test('days since another day ignore the hour', () {
      expect(DateTime(2027, 1, 1, 0, 5).calendarDaysSince(DateTime(2026, 12, 31, 23, 55)), 1);
      expect(DateTime(2026, 12, 31, 23).calendarDaysSince(DateTime(2026, 12, 31, 1)), 0);
    });

    test('startOfDay', () {
      final date = DateTime(2024, 1, 12, 15, 30);
      expect(date.startOfDay, DateTime(2024, 1, 12));
    });
  });

  group('ListExtensions', () {
    test('getOrNull', () {
      final list = [1, 2, 3];
      expect(list.getOrNull(0), 1);
      expect(list.getOrNull(2), 3);
      expect(list.getOrNull(3), isNull);
      expect(list.getOrNull(5), isNull);
      expect(list.getOrNull(-1), isNull);
    });
  });
}
