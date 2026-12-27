import 'package:intl/intl.dart';

import 'arabic_counts.dart';

/// Date formatting utilities with Arabic locale support.
class DateFormatter {
  DateFormatter._();

  /// Local time for a timestamp from the API. Responses are converted to
  /// local time as they arrive (see `DateTimeInterceptor`), so only a value
  /// still in UTC, such as one built with `toUtc()`, needs converting.
  static DateTime apiUtcToLocal(DateTime value) =>
      value.isUtc ? value.toLocal() : value;

  /// Format date as "12 يناير 2024" (Arabic) or "12 January 2024" (English).
  static String formatLong(DateTime date, {String locale = 'ar'}) {
    return DateFormat('dd MMMM yyyy', locale).format(date);
  }

  /// Format date as "12/01/2024".
  static String formatShort(DateTime date) {
    return DateFormat('dd/MM/yyyy').format(date);
  }

  /// Format time as "09:30 ص" (Arabic) or "09:30 AM" (English).
  static String formatTime(DateTime date, {String locale = 'ar'}) {
    return DateFormat('hh:mm a', locale).format(date);
  }

  static const _minutesAr = ArabicNoun(one: 'دقيقة', two: 'دقيقتين', few: 'دقايق', many: 'دقيقة');
  static const _hoursAr = ArabicNoun(one: 'ساعة', two: 'ساعتين', few: 'ساعات', many: 'ساعة');
  static const _daysAr = ArabicNoun(one: 'يوم', two: 'يومين', few: 'أيام', many: 'يوم');

  /// Format as relative time: "من 5 دقايق" / "5m ago". Arabic follows the plural rules:
  /// "من دقيقة", "من دقيقتين", "من 3 دقايق", "من 11 دقيقة". [now] defaults to the current time.
  static String formatRelative(DateTime date, {String locale = 'ar', DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(date);
    final isArabic = locale == 'ar';

    if (diff.inSeconds < 60) {
      return isArabic ? 'الآن' : 'Just now';
    }
    if (diff.inMinutes < 60) {
      return isArabic ? 'من ${_minutesAr.of(diff.inMinutes)}' : '${diff.inMinutes}m ago';
    }
    if (diff.inHours < 24) {
      return isArabic ? 'من ${_hoursAr.of(diff.inHours)}' : '${diff.inHours}h ago';
    }
    if (diff.inDays < 7) {
      return isArabic ? 'من ${_daysAr.of(diff.inDays)}' : '${diff.inDays}d ago';
    }
    return formatShort(date);
  }

  /// Check if a date is today.
  static bool isToday(DateTime date) => _isSameDay(date, DateTime.now());

  /// Check if a date is tomorrow.
  static bool isTomorrow(DateTime date) =>
      _isSameDay(date, DateTime.now().add(const Duration(days: 1)));

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
