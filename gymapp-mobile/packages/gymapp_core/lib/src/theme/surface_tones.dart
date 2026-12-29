import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Soft fills and muted text that stay readable in both light and dark mode.
///
/// A fixed light grey (`AppColors.grey50`, `grey100`) behind the theme's text turns into light
/// text on a near-white box in dark mode. These follow the theme instead.
extension SurfaceTones on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  /// A quiet panel inside a card (a quote, a note).
  Color get softFill => isDarkMode ? Colors.white.withValues(alpha: 0.06) : AppColors.grey50;

  /// The empty part of a progress bar, or a neutral chip.
  Color get trackFill => isDarkMode ? Colors.white.withValues(alpha: 0.10) : AppColors.grey100;

  /// Secondary text on a card.
  Color get mutedText => isDarkMode ? AppColors.grey400 : AppColors.grey500;

  /// Neutral text on a [trackFill] chip.
  Color get chipText => isDarkMode ? AppColors.grey300 : AppColors.grey600;

  /// The empty part of a progress bar that has to be seen on a card.
  Color get barTrack => isDarkMode ? Colors.white.withValues(alpha: 0.14) : AppColors.grey200;

  /// A text button on a card: the gym's colour, or white where that would be too dark to read.
  Color get linkText => isDarkMode ? AppColors.textPrimaryDark : Theme.of(this).colorScheme.primary;

  /// Green words and icons: progress, a finished day.
  Color get goodText => isDarkMode ? const Color(0xFF6EE7A8) : const Color(0xFF166534);

  /// Words and icons in a status colour (green, amber, red), light enough for the dark look.
  Color wordsIn(Color status) => isDarkMode ? accentOnDark(status) : status;

  /// Words in the gym's colour, on the page or on a card. The colour itself is too dark to read on
  /// the dark look's navy.
  Color get accentText => wordsIn(Theme.of(this).colorScheme.primary);
}

/// [accent] light enough for words on a dark page.
Color accentOnDark(Color accent) => Color.lerp(accent, AppColors.white, 0.45)!;
