import 'package:flutter/material.dart';

/// Extension methods for common types used throughout the app.

extension StringExtensions on String {
  /// Check if string is a valid phone number.
  bool get isPhone =>
      RegExp(r'^(\+?2)?0[0-9]{10}$').hasMatch(replaceAll(RegExp(r'[\s-]'), ''));

  /// Truncate with ellipsis.
  String truncate(int maxLength) {
    if (length <= maxLength) return this;
    return '${substring(0, maxLength)}...';
  }

  /// Get initials from a name: the first letter of the first and last words.
  ///
  /// Brackets, dots and other marks never count, and an empty name gives an
  /// empty string. Two Arabic letters are kept apart so they don't join into
  /// one shape inside the avatar.
  String get initials {
    final words = split(RegExp(r'\s+'))
        .map((word) => word.replaceAll(_notLetterOrDigit, ''))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';
    final first = String.fromCharCode(words.first.runes.first).toUpperCase();
    if (words.length == 1) return first;
    final last = String.fromCharCode(words.last.runes.first).toUpperCase();
    final arabic = _arabicLetter.hasMatch(first) && _arabicLetter.hasMatch(last);
    return arabic ? '$first\u200C$last' : '$first$last';
  }

  static final _notLetterOrDigit = RegExp(r'[^\p{L}\p{N}]', unicode: true);
  static final _arabicLetter = RegExp(r'[\u0600-\u06FF]');
}

extension DateTimeExtensions on DateTime {
  /// Check if this date is today.
  bool get isToday {
    final now = DateTime.now();
    return year == now.year && month == now.month && day == now.day;
  }

  /// Check if this date is tomorrow.
  bool get isTomorrow {
    return calendarDaysSince(DateTime.now()) == 1;
  }

  /// Check if this date is yesterday.
  bool get isYesterday {
    return calendarDaysSince(DateTime.now()) == -1;
  }

  /// Get start of day.
  DateTime get startOfDay => DateTime(year, month, day);

  /// Get start of week (Saturday for Arabic/Egyptian calendar).
  DateTime get startOfWeek {
    final daysFromSaturday = (weekday + 1) % 7;
    return daysBefore(daysFromSaturday);
  }

  /// Midnight [days] calendar days earlier. Taking hours off instead lands at 23:00 or 01:00
  /// when Egypt's clocks change in between.
  DateTime daysBefore(int days) => DateTime(year, month, day - days);

  /// Whole calendar days since [earlier], whatever the clocks did in between.
  int calendarDaysSince(DateTime earlier) =>
      DateTime.utc(year, month, day).difference(DateTime.utc(earlier.year, earlier.month, earlier.day)).inDays;

}

extension ListExtensions<T> on List<T> {
  /// Safely get element at index or null.
  T? getOrNull(int index) {
    if (index < 0 || index >= length) return null;
    return this[index];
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
  bool get isArabic => Localizations.localeOf(this).languageCode == 'ar';

  /// Check if the layout is RTL.
  bool get isRtl => Directionality.of(this) == TextDirection.rtl;

  /// Check if dark mode is active.
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// Show a snackbar.
  void showSnackBar(
    String message, {
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
    bool isError = false,
  }) {
    ScaffoldMessenger.of(this).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: duration,
        action: action,
        backgroundColor: isError ? Colors.red : null,
      ),
    );
  }

  /// Check if tablet.
  bool get isTablet => screenWidth >= 600;
}
