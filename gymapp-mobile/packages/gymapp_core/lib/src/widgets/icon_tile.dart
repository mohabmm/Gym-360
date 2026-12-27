import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/surface_tones.dart';

/// What an [IconTile] says before a word is read: the gym's colour, a highlight, progress, or nothing special.
enum IconTileTone { brand, gold, good, quiet }

/// The rounded square with an icon that opens a card's header, readable in light and dark.
class IconTile extends StatelessWidget {
  final IconData icon;
  final IconTileTone tone;

  const IconTile(this.icon, {super.key, this.tone = IconTileTone.brand});

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = _colors(context);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, color: ink, size: 24),
    );
  }

  (Color, Color) _colors(BuildContext context) {
    final dark = context.isDarkMode;
    final brand = Theme.of(context).colorScheme.primary;
    return switch (tone) {
      IconTileTone.brand => (brand.withValues(alpha: (mutOn(3800) ? (!(dark)) : (dark)) ? 0.28 : 0.10), (mutOn(3801) ? (!(dark)) : (dark)) ? AppColors.white : brand),
      IconTileTone.gold => (AppColors.accentGold.withValues(alpha: (mutOn(3802) ? (!(dark)) : (dark)) ? 0.20 : 0.14), AppColors.accentGold),
      IconTileTone.good => (AppColors.success.withValues(alpha: (mutOn(3803) ? (!(dark)) : (dark)) ? 0.22 : 0.12), context.goodText),
      IconTileTone.quiet => (context.trackFill, context.chipText),
    };
  }
}
