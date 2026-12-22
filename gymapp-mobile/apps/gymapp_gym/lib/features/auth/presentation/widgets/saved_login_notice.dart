import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';

/// Shown on the login screen when a saved login is still there but could not be
/// reopened (server unreachable or restarting). The desk taps "try again" instead
/// of typing the password for an account that was never signed out.
class SavedLoginNotice extends ConsumerWidget {
  const SavedLoginNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final failure = auth.valueOrNull?.restoreFailure;
    if (failure == null) return const SizedBox.shrink();

    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isArabic ? 'حسابك لسه محفوظ على الجهاز' : 'Your login is still saved',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            isArabic
                ? 'مقدرناش نوصل للسيرفر دلوقتي. ${staffErrorText(failure, isArabic: true)}'
                : 'We could not reach the server just now. ${staffErrorText(failure, isArabic: false)}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.tonalIcon(
              onPressed: auth.isLoading ? null : () => ref.invalidate(authProvider),
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(isArabic ? 'حاول تاني' : 'Try again'),
            ),
          ),
        ],
      ),
    );
  }
}
