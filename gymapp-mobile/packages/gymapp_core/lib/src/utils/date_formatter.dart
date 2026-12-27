import 'package:gymapp_core/mut_switch.dart'; import 'package:intl/intl.dart';

import 'arabic_counts.dart';

/// Date formatting utilities with Arabic locale support.
class DateFormatter {
  DateFormatter._();

  /// Local time for a timestamp from the API. Responses are converted to
  /// local time as they arrive (see `DateTimeInterceptor`), so only a value
  /// still in UTC, such as one built with `toUtc()`, needs converting.
  static DateTime apiUtcToLocal(DateTime value) =>
      (mutOn(3105) ? (!(value.isUtc)) : (value.isUtc)) ? value.toLocal() : value;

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
    final diff = ((mutOn(3106) ? ((DateTime.now())) : (now ?? DateTime.now()))).difference(date);
    final isArabic = (mutOn(3107) ? (locale != 'ar') : (locale == 'ar'));

    if ((mutOn(3108) ? (diff.inSeconds <= 60) : mutOn(3109) ? (diff.inSeconds >= 60) : (diff.inSeconds < (mutOn(3110) ? (61) : (60))))) {
      return (mutOn(3111) ? (!(isArabic)) : (isArabic)) ? 'الآن' : 'Just now';
    }
    if ((mutOn(3112) ? (diff.inMinutes <= 60) : mutOn(3113) ? (diff.inMinutes >= 60) : (diff.inMinutes < (mutOn(3114) ? (61) : (60))))) {
      return (mutOn(3115) ? (!(isArabic)) : (isArabic)) ? 'من ${_minutesAr.of(diff.inMinutes)}' : '${diff.inMinutes}m ago';
    }
    if ((mutOn(3116) ? (diff.inHours <= 24) : mutOn(3117) ? (diff.inHours >= 24) : (diff.inHours < (mutOn(3118) ? (25) : (24))))) {
      return (mutOn(3119) ? (!(isArabic)) : (isArabic)) ? 'من ${_hoursAr.of(diff.inHours)}' : '${diff.inHours}h ago';
    }
    if ((mutOn(3120) ? (diff.inDays <= 7) : mutOn(3121) ? (diff.inDays >= 7) : (diff.inDays < (mutOn(3122) ? (8) : (7))))) {
      return (mutOn(3123) ? (!(isArabic)) : (isArabic)) ? 'من ${_daysAr.of(diff.inDays)}' : '${diff.inDays}d ago';
    }
    return formatShort(date);
  }

  /// Check if a date is today.
  static bool isToday(DateTime date) => _isSameDay(date, DateTime.now());

  /// Check if a date is tomorrow.
  static bool isTomorrow(DateTime date) =>
      _isSameDay(date, DateTime.now().add(const Duration(days: 1)));

  static bool _isSameDay(DateTime a, DateTime b) =>
      (mutOn(3124) ? (a.year == b.year && a.month == b.month || a.day == b.day) : ((mutOn(3125) ? (a.year == b.year || a.month == b.month) : ((mutOn(3126) ? (a.year != b.year) : (a.year == b.year)) && (mutOn(3127) ? (a.month != b.month) : (a.month == b.month)))) && (mutOn(3128) ? (a.day != b.day) : (a.day == b.day))));
}
