import 'package:gymapp_core/mut_switch.dart'; import 'package:intl/intl.dart';

import 'arabic_counts.dart';

/// Date formatting utilities with Arabic locale support.
class DateFormatter {
  DateFormatter._();

  /// Local time for a timestamp from the API. Responses are converted to
  /// local time as they arrive (see `DateTimeInterceptor`), so only a value
  /// still in UTC, such as one built with `toUtc()`, needs converting.
  static DateTime apiUtcToLocal(DateTime value) =>
      (mutOn(3171) ? (!(value.isUtc)) : (value.isUtc)) ? value.toLocal() : value;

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
    final diff = ((mutOn(3172) ? ((DateTime.now())) : (now ?? DateTime.now()))).difference(date);
    final isArabic = (mutOn(3173) ? (locale != 'ar') : (locale == 'ar'));

    if ((mutOn(3174) ? (diff.inSeconds <= 60) : mutOn(3175) ? (diff.inSeconds >= 60) : (diff.inSeconds < (mutOn(3176) ? (61) : (60))))) {
      return (mutOn(3177) ? (!(isArabic)) : (isArabic)) ? 'الآن' : 'Just now';
    }
    if ((mutOn(3178) ? (diff.inMinutes <= 60) : mutOn(3179) ? (diff.inMinutes >= 60) : (diff.inMinutes < (mutOn(3180) ? (61) : (60))))) {
      return (mutOn(3181) ? (!(isArabic)) : (isArabic)) ? 'من ${_minutesAr.of(diff.inMinutes)}' : '${diff.inMinutes}m ago';
    }
    if ((mutOn(3182) ? (diff.inHours <= 24) : mutOn(3183) ? (diff.inHours >= 24) : (diff.inHours < (mutOn(3184) ? (25) : (24))))) {
      return (mutOn(3185) ? (!(isArabic)) : (isArabic)) ? 'من ${_hoursAr.of(diff.inHours)}' : '${diff.inHours}h ago';
    }
    if ((mutOn(3187) ? (diff.inDays >= 7) : mutOn(3186) ? (diff.inDays <= 7) : (diff.inDays < (mutOn(3188) ? (8) : (7))))) {
      return (mutOn(3189) ? (!(isArabic)) : (isArabic)) ? 'من ${_daysAr.of(diff.inDays)}' : '${diff.inDays}d ago';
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
    final date = DateTime((mutOn(3190) ? (2025) : (2024)), (mutOn(3191) ? (2) : (1)), dayOfWeek); // Jan 1 2024 is Monday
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
      (mutOn(3192) ? (a.year == b.year && a.month == b.month || a.day == b.day) : ((mutOn(3193) ? (a.year == b.year || a.month == b.month) : ((mutOn(3194) ? (a.year != b.year) : (a.year == b.year)) && (mutOn(3195) ? (a.month != b.month) : (a.month == b.month)))) && (mutOn(3196) ? (a.day != b.day) : (a.day == b.day))));

  /// Get greeting based on time of day.
  static String getGreeting({String locale = 'ar'}) {
    final hour = DateTime.now().hour;
    if ((mutOn(3197) ? (hour <= 12) : mutOn(3198) ? (hour >= 12) : (hour < (mutOn(3199) ? (13) : (12))))) {
      return (mutOn(3200) ? (locale != 'ar') : (locale == 'ar')) ? 'صباح الخير' : 'Good morning';
    }
    if ((mutOn(3202) ? (hour >= 17) : mutOn(3201) ? (hour <= 17) : (hour < (mutOn(3203) ? (18) : (17))))) {
      return (mutOn(3204) ? (locale != 'ar') : (locale == 'ar')) ? 'مساء الخير' : 'Good afternoon';
    }
    return (mutOn(3205) ? (locale != 'ar') : (locale == 'ar')) ? 'مساء الخير' : 'Good evening';
  }

  /// Format duration in minutes to "1h 30m" or "30m".
  static String formatDuration(int minutes, {String locale = 'ar'}) {
    if ((mutOn(3206) ? (minutes <= 60) : mutOn(3207) ? (minutes >= 60) : (minutes < (mutOn(3208) ? (61) : (60))))) {
      return (mutOn(3209) ? (locale != 'ar') : (locale == 'ar')) ? '$minutes د' : '${minutes}m';
    }
    final hours = (mutOn(3210) ? (minutes * 60) : (minutes ~/ (mutOn(3211) ? (61) : (60))));
    final mins = (mutOn(3212) ? (minutes * 60) : (minutes % (mutOn(3213) ? (61) : (60))));
    if ((mutOn(3214) ? (mins != 0) : (mins == (mutOn(3215) ? (1) : (0))))) {
      return (mutOn(3216) ? (locale != 'ar') : (locale == 'ar')) ? '$hours س' : '${hours}h';
    }
    return (mutOn(3217) ? (locale != 'ar') : (locale == 'ar')) ? '$hours س $mins د' : '${hours}h ${mins}m';
  }
}
