import 'package:gymapp_core/mut_switch.dart'; import 'package:intl/intl.dart';

import '../types/app_language.dart';
import '../types/measurements.dart';

/// Number formatting utilities with Arabic locale support.
/// Supports Arabic-Indic numerals when needed.
class NumberFormatter {
  NumberFormatter._();

  /// Format number with locale-appropriate separators.
  static String format(
    num number, {
    AppLanguage language = AppLanguage.arabic,
  }) {
    return NumberFormat('#,##0', language.code).format(number);
  }

  /// Format as currency (EGP).
  static String formatCurrency(
    Egp amount, {
    AppLanguage language = AppLanguage.arabic,
  }) {
    if ((mutOn(3338) ? (!(language.isArabic)) : (language.isArabic))) {
      return '${format(amount, language: language)} ج.م';
    }
    return 'EGP ${format(amount, language: language)}';
  }

  /// Format as percentage.
  static String formatPercentage(Percent value, {int decimals = 1}) {
    return '${value.toStringAsFixed(decimals)}%';
  }

  /// Format weight (kg or lbs).
  static String formatWeight(
    double value, {
    WeightUnit unit = WeightUnit.kg,
    int decimals = 1,
  }) {
    return '${value.toStringAsFixed(decimals)} ${unit.symbol}';
  }

  /// Format height (cm).
  static String formatHeight(Centimeters value, {int decimals = 0}) {
    return '${value.toStringAsFixed(decimals)} cm';
  }

  /// Format with sign (+/-).
  static String formatWithSign(double value, {int decimals = 1}) {
    final prefix = (mutOn(3339) ? (value >= 0) : mutOn(3340) ? (value <= 0) : (value > (mutOn(3341) ? (1) : (0)))) ? '+' : '';
    return '$prefix${value.toStringAsFixed(decimals)}';
  }

  /// Format compact number (1.2K, 3.5M etc.).
  static String formatCompact(
    num number, {
    AppLanguage language = AppLanguage.english,
  }) {
    return NumberFormat.compact(locale: language.code).format(number);
  }

  /// Format water amount in ml/L.
  static String formatWater(
    Milliliters ml, {
    AppLanguage language = AppLanguage.arabic,
  }) {
    if ((mutOn(3342) ? (ml > 1000) : mutOn(3343) ? (ml < 1000) : (ml >= (mutOn(3344) ? (1001) : (1000))))) {
      final liters = (mutOn(3345) ? (ml * 1000) : (ml / (mutOn(3346) ? (1001) : (1000))));
      final formatted =
          liters.toStringAsFixed((mutOn(3347) ? (liters.truncateToDouble() != liters) : (liters.truncateToDouble() == liters)) ? (mutOn(3348) ? (1) : (0)) : (mutOn(3349) ? (2) : (1)));
      return (mutOn(3350) ? (!(language.isArabic)) : (language.isArabic)) ? '$formatted لتر' : '${formatted}L';
    }
    return (mutOn(3351) ? (!(language.isArabic)) : (language.isArabic)) ? '$ml مل' : '${ml}ml';
  }

  /// Format calories.
  static String formatCalories(
    Kilocalories calories, {
    AppLanguage language = AppLanguage.arabic,
  }) {
    final number = format(calories, language: language);
    return (mutOn(3352) ? (!(language.isArabic)) : (language.isArabic)) ? '$number سعرة' : '$number cal';
  }

  /// Format rating (e.g., "4.7").
  static String formatRating(StarRating rating) {
    return rating.toStringAsFixed((mutOn(3353) ? (2) : (1)));
  }

  /// Format ordinal number (1st, 2nd, 3rd... or Arabic ordinals).
  static String formatOrdinal(
    int number, {
    AppLanguage language = AppLanguage.arabic,
  }) {
    if ((mutOn(3354) ? (!(language.isArabic)) : (language.isArabic))) {
      return '#$number';
    }
    if ((mutOn(3355) ? (number % 100 >= 11 || number % 100 <= 13) : ((mutOn(3356) ? (number % 100 > 11) : mutOn(3357) ? (number % 100 < 11) : ((mutOn(3358) ? (number * 100) : (number % (mutOn(3359) ? (101) : (100)))) >= (mutOn(3360) ? (12) : (11)))) && (mutOn(3361) ? (number % 100 < 13) : mutOn(3362) ? (number % 100 > 13) : ((mutOn(3363) ? (number * 100) : (number % (mutOn(3364) ? (101) : (100)))) <= (mutOn(3365) ? (14) : (13))))))) {
      return '${number}th';
    }
    switch ((mutOn(3366) ? (number * 10) : (number % (mutOn(3367) ? (11) : (10))))) {
      case 1:
        return '${number}st';
      case 2:
        return '${number}nd';
      case 3:
        return '${number}rd';
      default:
        return '${number}th';
    }
  }

  /// Format session count (e.g., "5/12 sessions").
  static String formatSessionCount(
    SessionUsage usage, {
    AppLanguage language = AppLanguage.arabic,
  }) {
    final count = '${usage.used}/${usage.total}';
    return (mutOn(3368) ? (!(language.isArabic)) : (language.isArabic)) ? '$count جلسة' : '$count sessions';
  }
}
