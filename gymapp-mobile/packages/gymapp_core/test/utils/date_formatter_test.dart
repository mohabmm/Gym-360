import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  group('DateFormatter.formatShort', () {
    test('formats as dd/MM/yyyy', () {
      expect(DateFormatter.formatShort(DateTime(2024, 1, 12)), '12/01/2024');
    });
  });

  group('DateFormatter.formatTime24', () {
    test('formats as HH:mm', () {
      expect(DateFormatter.formatTime24(DateTime(2024, 1, 12, 9, 5)), '09:05');
      expect(DateFormatter.formatTime24(DateTime(2024, 1, 12, 23, 59)),
          '23:59');
    });
  });

  group('DateFormatter.formatRelative', () {
    test('shows "just now" within 60s', () {
      final now = DateTime.now().subtract(const Duration(seconds: 10));
      expect(DateFormatter.formatRelative(now, locale: 'en'), 'Just now');
      expect(DateFormatter.formatRelative(now, locale: 'ar'), 'الآن');
    });

    test('shows minutes ago', () {
      final d = DateTime.now().subtract(const Duration(minutes: 5));
      expect(DateFormatter.formatRelative(d, locale: 'en'), '5m ago');
    });

    test('shows hours ago', () {
      final d = DateTime.now().subtract(const Duration(hours: 3));
      expect(DateFormatter.formatRelative(d, locale: 'en'), '3h ago');
    });

    test('shows days ago', () {
      final d = DateTime.now().subtract(const Duration(days: 2));
      expect(DateFormatter.formatRelative(d, locale: 'en'), '2d ago');
    });

    // Arabic used one form for every count: "منذ 2 دقيقة", "منذ 3 ساعة".
    test('Arabic follows the plural rules: one, two, 3 to 10, 11 and up', () {
      final now = DateTime(2026, 12, 26, 12);
      final expected = <Duration, String>{
        const Duration(minutes: 1): 'من دقيقة',
        const Duration(minutes: 2): 'من دقيقتين',
        const Duration(minutes: 3): 'من 3 دقايق',
        const Duration(minutes: 10): 'من 10 دقايق',
        const Duration(minutes: 11): 'من 11 دقيقة',
        const Duration(minutes: 59): 'من 59 دقيقة',
        const Duration(hours: 1): 'من ساعة',
        const Duration(hours: 2): 'من ساعتين',
        const Duration(hours: 3): 'من 3 ساعات',
        const Duration(hours: 11): 'من 11 ساعة',
        const Duration(hours: 23): 'من 23 ساعة',
        const Duration(days: 1): 'من يوم',
        const Duration(days: 2): 'من يومين',
        const Duration(days: 6): 'من 6 أيام',
      };

      for (final MapEntry(key: ago, value: text) in expected.entries) {
        expect(DateFormatter.formatRelative(now.subtract(ago), locale: 'ar', now: now), text, reason: '$ago ago');
      }
    });

    test('falls back to the date from the 7th day on', () {
      final now = DateTime(2026, 12, 27, 12);
      String at(int days) => DateFormatter.formatRelative(now.subtract(Duration(days: days)), locale: 'en', now: now);
      expect([at(6), at(7), at(30)], ['6d ago', '20/12/2026', '27/11/2026']);
    });
  });

  group('DateFormatter.isToday / isTomorrow', () {
    test('today', () {
      expect(DateFormatter.isToday(DateTime.now()), isTrue);
      expect(DateFormatter.isToday(DateTime(2000, 1, 1)), isFalse);
    });

    test('tomorrow', () {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      expect(DateFormatter.isTomorrow(tomorrow), isTrue);
      expect(DateFormatter.isTomorrow(DateTime.now()), isFalse);
    });
  });

  group('DateFormatter.formatDuration', () {
    test('< 60 min returns minutes', () {
      expect(DateFormatter.formatDuration(45, locale: 'en'), '45m');
      expect(DateFormatter.formatDuration(45, locale: 'ar'), '45 د');
    });

    test('exact hours', () {
      expect(DateFormatter.formatDuration(60, locale: 'en'), '1h');
      expect(DateFormatter.formatDuration(120, locale: 'en'), '2h');
      expect(DateFormatter.formatDuration(120, locale: 'ar'), '2 س');
    });

    test('hours with minutes', () {
      expect(DateFormatter.formatDuration(90, locale: 'en'), '1h 30m');
      expect(DateFormatter.formatDuration(90, locale: 'ar'), '1 س 30 د');
    });
  });

  group('DateFormatter.getGreeting', () {
    test('is a greeting, not the answer to one («مساء النور»), and changes at noon and at five', () {
      (String, String) at(int hour, [int minute = 0]) {
        final now = DateTime(2026, 12, 27, hour, minute);
        return (DateFormatter.getGreeting(now: now), DateFormatter.getGreeting(locale: 'en', now: now));
      }

      expect(at(11, 59), ('صباح الخير', 'Good morning'));
      expect(at(12), ('مساء الخير', 'Good afternoon'));
      expect(at(16, 59), ('مساء الخير', 'Good afternoon'));
      expect(at(17), ('مساء الخير', 'Good evening'));
    });
  });
}
