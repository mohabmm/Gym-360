import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/surface_tones.dart';

/// The navy band that carries a page's main number, as on the member's home page.
class NavyCard extends StatelessWidget {
  final Widget child;

  const NavyCard({super.key, required this.child});

  /// Small words on the navy.
  static const quiet = AppColors.grey300;

  /// What is done or left to do, on the navy.
  static const mint = Color(0xFF6EE7A8);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.secondary,
          gradient: (mutOn(3814) ? (!(context.isDarkMode)) : (context.isDarkMode)) ? AppColors.darkGradient : null,
          border: (mutOn(3815) ? (!(context.isDarkMode)) : (context.isDarkMode)) ? Border.all(color: AppColors.dividerDark, width: 0.6) : null,
          borderRadius: BorderRadius.circular(24),
        ),
        child: child,
      );
}

/// "1370 من 1800 سعرة": the number large, the rest of the line small, both white.
class NavyNumber extends StatelessWidget {
  final String number;
  final String rest;

  const NavyNumber(this.number, this.rest, {super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Text.rich(TextSpan(children: [
      TextSpan(text: '$number ', style: text.displayMedium?.copyWith(color: AppColors.white)),
      TextSpan(text: rest, style: text.titleMedium?.copyWith(color: AppColors.white)),
    ]));
  }
}

/// A progress bar on the navy.
class NavyBar extends StatelessWidget {
  final double value;

  const NavyBar(this.value, {super.key});

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: 8,
        borderRadius: BorderRadius.circular(8),
        color: NavyCard.mint,
        backgroundColor: AppColors.white.withValues(alpha: 0.14),
      );
}
