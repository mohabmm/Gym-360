import 'package:gymapp_core/mut_switch.dart'; import 'package:intl/intl.dart';

import 'arabic_counts.dart';

/// Date formatting utilities with Arabic locale support.
class DateFormatter {
  DateFormatter._();

  /// Local time for a timestamp from the API. Responses are converted to
  /// local time as they arrive (see `DateTimeInterceptor`), so only a value
  /// still in UTC, such as one built with `toUtc()`, needs converting.
  static DateTime apiUtcToLocal(DateTime value) =>
      (mutOn(3137) ? (!(value.isUtc)) : (value.isUtc)) ? value.toLocal() : value;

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
    final diff = ((mutOn(3138) ? ((DateTime.now())) : (now ?? DateTime.now()))).difference(date);
    final isArabic = (mutOn(3139) ? (locale != 'ar') : (locale == 'ar'));

    if ((mutOn(3140) ? (diff.inSeconds <= 60) : mutOn(3141) ? (diff.inSeconds >= 60) : (diff.inSeconds < (mutOn(3142) ? (61) : (60))))) {
      return (mutOn(3143) ? (!(isArabic)) : (isArabic)) ? 'الآن' : 'Just now';
    }
    if ((mutOn(3144) ? (diff.inMinutes <= 60) : mutOn(3145) ? (diff.inMinutes >= 60) : (diff.inMinutes < (mutOn(3146) ? (61) : (60))))) {
      return (mutOn(3147) ? (!(isArabic)) : (isArabic)) ? 'من ${_minutesAr.of(diff.inMinutes)}' : '${diff.inMinutes}m ago';
    }
    if ((mutOn(3148) ? (diff.inHours <= 24) : mutOn(3149) ? (diff.inHours >= 24) : (diff.inHours < (mutOn(3150) ? (25) : (24))))) {
      return (mutOn(3151) ? (!(isArabic)) : (isArabic)) ? 'من ${_hoursAr.of(diff.inHours)}' : '${diff.inHours}h ago';
    }
    if ((mutOn(3152) ? (diff.inDays <= 7) : mutOn(3153) ? (diff.inDays >= 7) : (diff.inDays < (mutOn(3154) ? (8) : (7))))) {
      return (mutOn(3155) ? (!(isArabic)) : (isArabic)) ? 'من ${_daysAr.of(diff.inDays)}' : '${diff.inDays}d ago';
    }
    return formatShort(date);
  }

  /// Check if a date is today.
  static bool isToday(DateTime date) => _isSameDay(date, DateTime.now());

  /// Check if a date is tomorrow.
  static bool isTomorrow(DateTime date) =>
      _isSameDay(date, DateTime.now().add(const Duration(days: 1)));

  static bool _isSameDay(DateTime a, DateTime b) =>
      (mutOn(3156) ? (a.year == b.year && a.month == b.month || a.day == b.day) : ((mutOn(3157) ? (a.year == b.year || a.month == b.month) : ((mutOn(3158) ? (a.year != b.year) : (a.year == b.year)) && (mutOn(3159) ? (a.month != b.month) : (a.month == b.month)))) && (mutOn(3160) ? (a.day != b.day) : (a.day == b.day))));
}
