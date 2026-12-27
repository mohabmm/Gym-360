import 'package:flutter/material.dart';
import '../models/gym_branding_model.dart';
import 'app_colors.dart';

/// Dynamic gym branding support.
/// Fetched on login and cached. Re-fetched on app open.
/// If gym_branding feature is disabled (Free/Starter), uses default GymApp theme.
class GymBrandingTheme {
  final GymBrandingModel? branding;

  const GymBrandingTheme({this.branding});

  /// Default branding with GymApp green.
  static const GymBrandingTheme defaultBranding = GymBrandingTheme();

  /// Primary color from gym branding or default.
  Color get primaryColor {
    if (branding?.primaryColor != null) {
      return AppColors.fromHex(branding!.primaryColor);
    }
    return AppColors.primary;
  }

  /// Secondary color from gym branding or default.
  Color get secondaryColor {
    if (branding?.secondaryColor != null) {
      return AppColors.fromHex(branding!.secondaryColor);
    }
    return AppColors.secondary;
  }

  /// Gym logo URL if available.
  String? get logoUrl => branding?.logoUrl;

  /// Cover photo URL if available.
  String? get coverPhotoUrl => branding?.coverPhotoUrl;

  /// Whether custom branding is active.
  bool get hasCustomBranding =>
      branding != null &&
      branding!.primaryColor.toUpperCase() != '#C41E3A' &&
      branding!.primaryColor.toUpperCase() != '#10B981';

  /// Generate a ColorScheme from the gym branding.
  /// Tertiary is tuned to the premium gold accent so surfaces picked up
  /// via `colorScheme.tertiary` on the mobile side render consistently
  /// with the web persona.
  ColorScheme colorScheme({required Brightness brightness}) {
    final greys = brightness == Brightness.dark ? _Greys.dark : _Greys.light;
    return ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: brightness,
      primary: primaryColor,
      // The seed gives dark words on the gym's colour in dark mode; every other button has white ones.
      onPrimary: AppColors.white,
      secondary: secondaryColor,
      // Soft buttons: a light wash of the gym's colour with a readable shade of it on top.
      secondaryContainer: Color.alphaBlend(primaryColor.withValues(alpha: 0.12), greys.surface),
      onSecondaryContainer: Color.lerp(primaryColor, greys.ink, 0.4),
      tertiary: AppColors.accentGold,
      // The seed tints every dialog and menu with the gym's colour (a grey-green on a green gym).
      surface: greys.surface,
      surfaceContainerLowest: greys.surface,
      surfaceContainerLow: greys.raised,
      surfaceContainer: greys.raised,
      surfaceContainerHigh: greys.raised,
      surfaceContainerHighest: greys.filled,
      surfaceTint: Colors.transparent,
    );
  }
}

/// The app's own greys for what lies on the page: [surface], what is [raised] over it (dialogs,
/// menus) and what is [filled] in (a quiet box). [ink] is what a colour is mixed with to be read.
class _Greys {
  final Color surface;
  final Color raised;
  final Color filled;
  final Color ink;

  const _Greys({required this.surface, required this.raised, required this.filled, required this.ink});

  static const light = _Greys(
      surface: AppColors.surfaceLight, raised: AppColors.cardLight, filled: AppColors.grey100, ink: AppColors.grey900);
  static const dark = _Greys(
      surface: AppColors.surfaceDark, raised: AppColors.cardDark, filled: AppColors.grey700, ink: AppColors.white);
}
