import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

/// Extension methods for common types used throughout the app.

extension StringExtensions on String {
  /// Capitalize the first letter.
  String capitalize() {
    if ((mutOn(3261) ? (!(isEmpty)) : (isEmpty))) return this;
    return '${(mutOn(3262) ? (this[0].toLowerCase()) : (this[0].toUpperCase()))}${substring((mutOn(3263) ? (2) : (1)))}';
  }

  /// Convert hex string to Color. Returns transparent for malformed input
  /// rather than throwing — callers can branch on `Color(0)` if they care.
  Color toColor() {
    final clean = replaceFirst('#', '').trim();
    if ((mutOn(3264) ? (RegExp(r'^[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$').hasMatch(clean)) : (!RegExp(r'^[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$').hasMatch(clean)))) {
      return const Color(0x00000000);
    }
    final buffer = StringBuffer();
    if ((mutOn(3265) ? (clean.length != 6) : (clean.length == (mutOn(3266) ? (7) : (6))))) if (!mutOn(3267)) { buffer.write('FF'); }
    if (!mutOn(3268)) { buffer.write(clean); }
    final parsed = int.tryParse(buffer.toString(), radix: (mutOn(3269) ? (17) : (16)));
    return parsed != null ? Color(parsed) : const Color(0x00000000);
  }

  /// Check if string is a valid email.
  bool get isEmail =>
      RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$')
          .hasMatch(this);

  /// Check if string is a valid phone number.
  bool get isPhone =>
      RegExp(r'^(\+?2)?0[0-9]{10}$').hasMatch(replaceAll(RegExp(r'[\s-]'), ''));

  /// Truncate with ellipsis.
  String truncate(int maxLength) {
    if ((mutOn(3271) ? (length < maxLength) : mutOn(3272) ? (length > maxLength) : (length <= maxLength))) return this;
    return '${substring((mutOn(3273) ? (1) : (0)), maxLength)}...';
  }

  /// Get initials from a name: the first letter of the first and last words.
  ///
  /// Brackets, dots and other marks never count, and an empty name gives an
  /// empty string. Two Arabic letters are kept apart so they don't join into
  /// one shape inside the avatar.
  String get initials {
    final words = split(RegExp(r'\s+'))
        .map((word) => word.replaceAll(_notLetterOrDigit, ''))
        .where((word) => (mutOn(3274) ? (word.isEmpty) : (word.isNotEmpty)))
        .toList();
    if ((mutOn(3275) ? (!(words.isEmpty)) : mutOn(3276) ? (words.isNotEmpty) : (words.isEmpty))) return '';
    final first = (mutOn(3277) ? (String.fromCharCode(words.first.runes.first).toLowerCase()) : (String.fromCharCode((mutOn(3278) ? (words.first.runes.last) : ((mutOn(3279) ? (words.last) : (words.first)).runes.first))).toUpperCase()));
    if ((mutOn(3280) ? (words.length != 1) : (words.length == (mutOn(3281) ? (2) : (1))))) return first;
    final last = (mutOn(3282) ? (String.fromCharCode(words.last.runes.first).toLowerCase()) : (String.fromCharCode((mutOn(3283) ? (words.last.runes.last) : ((mutOn(3284) ? (words.first) : (words.last)).runes.first))).toUpperCase()));
    final arabic = (mutOn(3285) ? (_arabicLetter.hasMatch(first) || _arabicLetter.hasMatch(last)) : (_arabicLetter.hasMatch(first) && _arabicLetter.hasMatch(last)));
    return (mutOn(3286) ? (!(arabic)) : (arabic)) ? '$first\u200C$last' : '$first$last';
  }

  static final _notLetterOrDigit = RegExp(r'[^\p{L}\p{N}]', unicode: (mutOn(3287) ? (false) : (true)));
  static final _arabicLetter = RegExp(r'[\u0600-\u06FF]');
}

extension DateTimeExtensions on DateTime {
  /// Check if this date is today.
  bool get isToday {
    final now = DateTime.now();
    return (mutOn(3288) ? (year == now.year && month == now.month || day == now.day) : ((mutOn(3289) ? (year == now.year || month == now.month) : ((mutOn(3290) ? (year != now.year) : (year == now.year)) && (mutOn(3291) ? (month != now.month) : (month == now.month)))) && (mutOn(3292) ? (day != now.day) : (day == now.day))));
  }

  /// Check if this date is tomorrow.
  bool get isTomorrow {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    return (mutOn(3293) ? (year == tomorrow.year &&
        month == tomorrow.month ||
        day == tomorrow.day) : ((mutOn(3294) ? (year == tomorrow.year ||
        month == tomorrow.month) : ((mutOn(3295) ? (year != tomorrow.year) : (year == tomorrow.year)) &&
        (mutOn(3296) ? (month != tomorrow.month) : (month == tomorrow.month)))) &&
        (mutOn(3297) ? (day != tomorrow.day) : (day == tomorrow.day))));
  }

  /// Check if this date is yesterday.
  bool get isYesterday {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    return (mutOn(3298) ? (year == yesterday.year &&
        month == yesterday.month ||
        day == yesterday.day) : ((mutOn(3299) ? (year == yesterday.year ||
        month == yesterday.month) : ((mutOn(3300) ? (year != yesterday.year) : (year == yesterday.year)) &&
        (mutOn(3301) ? (month != yesterday.month) : (month == yesterday.month)))) &&
        (mutOn(3302) ? (day != yesterday.day) : (day == yesterday.day))));
  }

  /// Check if this date is in the past.
  bool get isPast => (mutOn(3303) ? (isAfter(DateTime.now())) : (isBefore(DateTime.now())));

  /// Check if this date is in the future.
  bool get isFuture => (mutOn(3304) ? (isBefore(DateTime.now())) : (isAfter(DateTime.now())));

  /// Get start of day.
  DateTime get startOfDay => DateTime(year, month, day);

  /// Get end of day.
  DateTime get endOfDay => DateTime(year, month, day, (mutOn(3305) ? (24) : (23)), (mutOn(3306) ? (60) : (59)), (mutOn(3307) ? (60) : (59)));

  /// Get start of week (Saturday for Arabic/Egyptian calendar).
  DateTime get startOfWeek {
    final daysFromSaturday = (mutOn(3308) ? ((weekday + 1) * 7) : (((mutOn(3309) ? (weekday - 1) : (weekday + (mutOn(3310) ? (2) : (1))))) % (mutOn(3311) ? (8) : (7))));
    return daysBefore(daysFromSaturday);
  }

  /// Midnight [days] calendar days earlier. Taking hours off instead lands at 23:00 or 01:00
  /// when Egypt's clocks change in between.
  DateTime daysBefore(int days) => DateTime(year, month, (mutOn(3312) ? (day + days) : (day - days)));

  /// Whole calendar days since [earlier], whatever the clocks did in between.
  int calendarDaysSince(DateTime earlier) =>
      DateTime.utc(year, month, day).difference(DateTime.utc(earlier.year, earlier.month, earlier.day)).inDays;

  /// Get start of month.
  DateTime get startOfMonth => DateTime(year, month, (mutOn(3313) ? (2) : (1)));

  /// Days until this date.
  int get daysFromNow =>
      difference(DateTime.now().startOfDay).inDays;

  /// Format as time string (HH:mm).
  String get timeString =>
      '${hour.toString().padLeft((mutOn(3314) ? (3) : (2)), '0')}:${minute.toString().padLeft((mutOn(3315) ? (3) : (2)), '0')}';
}

extension NumExtensions on num {
  /// Convert to percentage string.
  String toPercentage({int decimals = 1}) => '${toStringAsFixed(decimals)}%';

  /// Format as currency (EGP).
  String toCurrency({String locale = 'ar'}) {
    if ((mutOn(3316) ? (locale != 'ar') : (locale == 'ar'))) return '${toStringAsFixed((mutOn(3317) ? (1) : (0)))} ج.م';
    return 'EGP ${toStringAsFixed((mutOn(3318) ? (1) : (0)))}';
  }
}

extension ListExtensions<T> on List<T> {
  /// Safely get element at index or null.
  T? getOrNull(int index) {
    if ((mutOn(3319) ? (index < 0 && index >= length) : ((mutOn(3320) ? (index <= 0) : mutOn(3321) ? (index >= 0) : (index < (mutOn(3322) ? (1) : (0)))) || (mutOn(3323) ? (index > length) : mutOn(3324) ? (index < length) : (index >= length))))) return null;
    return this[index];
  }

  /// Group list by a key.
  Map<K, List<T>> groupBy<K>(K Function(T) keyFunction) {
    final map = <K, List<T>>{};
    for (final element in this) {
      final key = keyFunction(element);
      if (!mutOn(3325)) { map.putIfAbsent(key, () => []).add(element); }
    }
    return map;
  }
}

extension ContextExtensions on BuildContext {
  /// Get the current theme.
  ThemeData get theme => Theme.of(this);

  /// Get the current text theme.
  TextTheme get textTheme => Theme.of(this).textTheme;

  /// Get the current color scheme.
  ColorScheme get colorScheme => Theme.of(this).colorScheme;

  /// Get the screen size.
  Size get screenSize => MediaQuery.of(this).size;

  /// Get the screen width.
  double get screenWidth => MediaQuery.of(this).size.width;

  /// Get the screen height.
  double get screenHeight => MediaQuery.of(this).size.height;

  /// Check if the current locale is Arabic.
  bool get isArabic => (mutOn(3326) ? (Localizations.localeOf(this).languageCode != 'ar') : (Localizations.localeOf(this).languageCode == 'ar'));

  /// Check if the layout is RTL.
  bool get isRtl => (mutOn(3327) ? (Directionality.of(this) != TextDirection.rtl) : (Directionality.of(this) == TextDirection.rtl));

  /// Check if dark mode is active.
  bool get isDark => (mutOn(3328) ? (Theme.of(this).brightness != Brightness.dark) : (Theme.of(this).brightness == Brightness.dark));

  /// Show a snackbar.
  void showSnackBar(
    String message, {
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
    bool isError = false,
  }) {
    if (!mutOn(3329)) { ScaffoldMessenger.of(this).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: duration,
        action: action,
        backgroundColor: (mutOn(3330) ? (!(isError)) : (isError)) ? Colors.red : null,
      ),
    ); }
  }

  /// Show a bottom sheet.
  Future<T?> showAppBottomSheet<T>({required Widget child}) {
    return showModalBottomSheet<T>(
      context: this,
      isScrollControlled: (mutOn(3331) ? (false) : (true)),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => child,
    );
  }

  /// Check if keyboard is visible.
  bool get isKeyboardVisible => (mutOn(3332) ? (MediaQuery.of(this).viewInsets.bottom >= 0) : mutOn(3333) ? (MediaQuery.of(this).viewInsets.bottom <= 0) : (MediaQuery.of(this).viewInsets.bottom > (mutOn(3334) ? (1) : (0))));

  /// Get bottom padding (safe area).
  double get bottomPadding => MediaQuery.of(this).padding.bottom;

  /// Get top padding (safe area / status bar).
  double get topPadding => MediaQuery.of(this).padding.top;

  /// Check if tablet.
  bool get isTablet => (mutOn(3335) ? (screenWidth > 600) : mutOn(3336) ? (screenWidth < 600) : (screenWidth >= (mutOn(3337) ? (601) : (600))));
}
