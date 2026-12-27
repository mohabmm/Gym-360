import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

/// Extension methods for common types used throughout the app.

extension StringExtensions on String {
  /// Check if string is a valid phone number.
  bool get isPhone =>
      RegExp(r'^(\+?2)?0[0-9]{10}$').hasMatch(replaceAll(RegExp(r'[\s-]'), ''));

  /// Truncate with ellipsis.
  String truncate(int maxLength) {
    if ((mutOn(3220) ? (length < maxLength) : mutOn(3221) ? (length > maxLength) : (length <= maxLength))) return this;
    return '${substring((mutOn(3222) ? (1) : (0)), maxLength)}...';
  }

  /// Get initials from a name: the first letter of the first and last words.
  ///
  /// Brackets, dots and other marks never count, and an empty name gives an
  /// empty string. Two Arabic letters are kept apart so they don't join into
  /// one shape inside the avatar.
  String get initials {
    final words = split(RegExp(r'\s+'))
        .map((word) => word.replaceAll(_notLetterOrDigit, ''))
        .where((word) => (mutOn(3223) ? (word.isEmpty) : (word.isNotEmpty)))
        .toList();
    if ((mutOn(3224) ? (!(words.isEmpty)) : mutOn(3225) ? (words.isNotEmpty) : (words.isEmpty))) return '';
    final first = (mutOn(3226) ? (String.fromCharCode(words.first.runes.first).toLowerCase()) : (String.fromCharCode((mutOn(3227) ? (words.first.runes.last) : ((mutOn(3228) ? (words.last) : (words.first)).runes.first))).toUpperCase()));
    if ((mutOn(3229) ? (words.length != 1) : (words.length == (mutOn(3230) ? (2) : (1))))) return first;
    final last = (mutOn(3231) ? (String.fromCharCode(words.last.runes.first).toLowerCase()) : (String.fromCharCode((mutOn(3232) ? (words.last.runes.last) : ((mutOn(3233) ? (words.first) : (words.last)).runes.first))).toUpperCase()));
    final arabic = (mutOn(3234) ? (_arabicLetter.hasMatch(first) || _arabicLetter.hasMatch(last)) : (_arabicLetter.hasMatch(first) && _arabicLetter.hasMatch(last)));
    return (mutOn(3235) ? (!(arabic)) : (arabic)) ? '$first\u200C$last' : '$first$last';
  }

  static final _notLetterOrDigit = RegExp(r'[^\p{L}\p{N}]', unicode: (mutOn(3236) ? (false) : (true)));
  static final _arabicLetter = RegExp(r'[\u0600-\u06FF]');
}

extension DateTimeExtensions on DateTime {
  /// Check if this date is today.
  bool get isToday {
    final now = DateTime.now();
    return (mutOn(3237) ? (year == now.year && month == now.month || day == now.day) : ((mutOn(3238) ? (year == now.year || month == now.month) : ((mutOn(3239) ? (year != now.year) : (year == now.year)) && (mutOn(3240) ? (month != now.month) : (month == now.month)))) && (mutOn(3241) ? (day != now.day) : (day == now.day))));
  }

  /// Check if this date is tomorrow.
  bool get isTomorrow {
    return (mutOn(3242) ? (calendarDaysSince(DateTime.now()) != 1) : (calendarDaysSince(DateTime.now()) == (mutOn(3243) ? (2) : (1))));
  }

  /// Check if this date is yesterday.
  bool get isYesterday {
    return (mutOn(3244) ? (calendarDaysSince(DateTime.now()) != -1) : (calendarDaysSince(DateTime.now()) == -(mutOn(3245) ? (2) : (1))));
  }

  /// Get start of day.
  DateTime get startOfDay => DateTime(year, month, day);

  /// Get start of week (Saturday for Arabic/Egyptian calendar).
  DateTime get startOfWeek {
    final daysFromSaturday = (mutOn(3246) ? ((weekday + 1) * 7) : (((mutOn(3247) ? (weekday - 1) : (weekday + (mutOn(3248) ? (2) : (1))))) % (mutOn(3249) ? (8) : (7))));
    return daysBefore(daysFromSaturday);
  }

  /// Midnight [days] calendar days earlier. Taking hours off instead lands at 23:00 or 01:00
  /// when Egypt's clocks change in between.
  DateTime daysBefore(int days) => DateTime(year, month, (mutOn(3250) ? (day + days) : (day - days)));

  /// Whole calendar days since [earlier], whatever the clocks did in between.
  int calendarDaysSince(DateTime earlier) =>
      DateTime.utc(year, month, day).difference(DateTime.utc(earlier.year, earlier.month, earlier.day)).inDays;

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
  bool get isArabic => (mutOn(3251) ? (Localizations.localeOf(this).languageCode != 'ar') : (Localizations.localeOf(this).languageCode == 'ar'));

  /// Check if the layout is RTL.
  bool get isRtl => (mutOn(3252) ? (Directionality.of(this) != TextDirection.rtl) : (Directionality.of(this) == TextDirection.rtl));

  /// Check if dark mode is active.
  bool get isDark => (mutOn(3253) ? (Theme.of(this).brightness != Brightness.dark) : (Theme.of(this).brightness == Brightness.dark));

  /// Show a snackbar.
  void showSnackBar(
    String message, {
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
    bool isError = false,
  }) {
    if (!mutOn(3254)) { ScaffoldMessenger.of(this).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: duration,
        action: action,
        backgroundColor: (mutOn(3255) ? (!(isError)) : (isError)) ? Colors.red : null,
      ),
    ); }
  }

  /// Check if tablet.
  bool get isTablet => (mutOn(3256) ? (screenWidth > 600) : mutOn(3257) ? (screenWidth < 600) : (screenWidth >= (mutOn(3258) ? (601) : (600))));
}
