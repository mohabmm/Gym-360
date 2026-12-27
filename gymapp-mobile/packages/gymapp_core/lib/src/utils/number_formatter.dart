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
    if ((mutOn(3323) ? (!(language.isArabic)) : (language.isArabic))) {
      return '${format(amount, language: language)} ج.م';
    }
    return 'EGP ${format(amount, language: language)}';
  }

  /// Format compact number (1.2K, 3.5M etc.).
  static String formatCompact(
    num number, {
    AppLanguage language = AppLanguage.english,
  }) {
    return NumberFormat.compact(locale: language.code).format(number);
  }
}
