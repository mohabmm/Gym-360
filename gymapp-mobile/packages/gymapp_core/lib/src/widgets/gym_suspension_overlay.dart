import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Full-screen overlay shown when a gym is suspended.
/// No dismiss button -- only removed when gym_reactivated push received.
/// Different messages for trainee/trainer vs staff apps.
class GymSuspensionOverlay extends StatelessWidget {
  /// Whether this is for the gym staff app (read-only mode vs fully blocked).
  final bool isStaffApp;

  /// Whether this is for the kiosk.
  final bool isKiosk;

  /// Optional child for staff app (read-only mode shows content underneath).
  final Widget? child;

  /// Asks again whether the gym is back; without it no button shows.
  final VoidCallback? onRetry;

  const GymSuspensionOverlay({
    super.key,
    this.isStaffApp = false,
    this.isKiosk = false,
    this.child,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';

    if (isKiosk) {
      return Container(
        color: AppColors.kioskBackground,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.block,
                size: 80,
                color: AppColors.kioskError,
              ),
              const SizedBox(height: 24),
              Text(
                isArabic
                    ? 'هذا الجيم غير متاح حاليا'
                    : 'This gym is temporarily unavailable',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.kioskText,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                isArabic
                    ? 'يرجى التواصل مع إدارة الجيم'
                    : 'Please contact gym management',
                style: TextStyle(
                  fontSize: 18,
                  color: AppColors.kioskText.withOpacity(0.7),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    if (isStaffApp) {
      // Staff app: read-only mode with banner
      return Stack(
        children: [
          if (child != null) child!,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.error,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.error.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.white,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isArabic
                            ? 'اشتراكك معلق. تواصل مع دعم جيم 360 لإعادة التفعيل.'
                            : 'Your subscription is suspended. Contact Gym 360 support to reactivate.',
                        style: const TextStyle(
                          color: AppColors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return _appPaused(context, isArabic);
  }

  /// Trainee/Trainer app: full-screen overlay, no dismiss.
  Widget _appPaused(BuildContext context, bool isArabic) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.error.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.block,
                    size: 64,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  isArabic ? 'التطبيق متوقف مؤقتًا' : 'The app is paused',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  isArabic
                      ? 'التطبيق مش شغال في الجيم بتاعك دلوقتي. كل بياناتك محفوظة. لأي سؤال كلّم إدارة الجيم.'
                      : 'The app is not running at your gym right now. All your data is safe. For any question, ask the gym.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withOpacity(0.7),
                      ),
                  textAlign: TextAlign.center,
                ),
                if (onRetry case final onRetry?) ...[
                  const SizedBox(height: 24),
                  OutlinedButton(onPressed: onRetry, child: Text(isArabic ? 'جرّب تاني' : 'Try again')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
