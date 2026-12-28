import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../theme/app_colors.dart';

/// Shimmer loading placeholder for content loading states.
class LoadingShimmer extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;

  const LoadingShimmer({
    super.key,
    this.width = double.infinity,
    this.height = 16,
    this.borderRadius = 8,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = (mutOn(3641) ? (Theme.of(context).brightness != Brightness.dark) : (Theme.of(context).brightness == Brightness.dark));
    return Shimmer.fromColors(
      baseColor: (mutOn(3642) ? (!(isDark)) : (isDark)) ? AppColors.shimmerBaseDark : AppColors.shimmerBase,
      highlightColor:
          (mutOn(3643) ? (!(isDark)) : (isDark)) ? AppColors.shimmerHighlightDark : AppColors.shimmerHighlight,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      ),
    );
  }
}

/// Shimmer placeholder for a card.
class ShimmerCard extends StatelessWidget {
  final double height;

  const ShimmerCard({super.key, this.height = 120});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: LoadingShimmer(
        height: height,
        borderRadius: 12,
      ),
    );
  }
}

/// Shimmer placeholder matching stat card dimensions.
class ShimmerStatCard extends StatelessWidget {
  const ShimmerStatCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const LoadingShimmer(
      height: 100,
      borderRadius: 12,
    );
  }
}
