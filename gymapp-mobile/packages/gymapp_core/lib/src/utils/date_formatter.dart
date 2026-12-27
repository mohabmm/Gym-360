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

  /// Format time in 24h format.
  static String formatTime24(DateTime date) {
    return DateFormat('HH:mm').format(date);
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

  /// Format date and time together.
  static String formatDateTime(DateTime date, {String locale = 'ar'}) {
    return '${formatShort(date)} ${formatTime(date, locale: locale)}';
  }

  /// Format day of week: "السبت" / "Saturday".
  static String formatDayOfWeek(int dayOfWeek, {String locale = 'ar'}) {
    // Create a DateTime for the given day (using a known Saturday = 6)
    final date = DateTime(2024, 1, dayOfWeek); // Jan 1 2024 is Monday
    return DateFormat('EEEE', locale).format(date);
  }

  /// Format month and year: "يناير 2024" / "January 2024".
  static String formatMonthYear(DateTime date, {String locale = 'ar'}) {
    return DateFormat('MMMM yyyy', locale).format(date);
  }

  /// Check if a date is today.
  static bool isToday(DateTime date) => _isSameDay(date, DateTime.now());

  /// Check if a date is tomorrow.
  static bool isTomorrow(DateTime date) =>
      _isSameDay(date, DateTime.now().add(const Duration(days: 1)));

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Get greeting based on time of day.
  static String getGreeting({String locale = 'ar', DateTime? now}) {
    final hour = (now ?? DateTime.now()).hour;
    if (hour < 12) {
      return locale == 'ar' ? 'صباح الخير' : 'Good morning';
    }
    if (hour < 17) {
      return locale == 'ar' ? 'مساء الخير' : 'Good afternoon';
    }
    return locale == 'ar' ? 'مساء الخير' : 'Good evening';
  }

  /// Format duration in minutes to "1h 30m" or "30m".
  static String formatDuration(int minutes, {String locale = 'ar'}) {
    if (minutes < 60) {
      return locale == 'ar' ? '$minutes د' : '${minutes}m';
    }
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    if (mins == 0) {
      return locale == 'ar' ? '$hours س' : '${hours}h';
    }
    return locale == 'ar' ? '$hours س $mins د' : '${hours}h ${mins}m';
  }
}
