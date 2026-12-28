import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/friendly_error.dart';
import '../../../../core/providers.dart';
import '../../../../core/reloads.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../providers/settings_providers.dart';

/// Closes the account for good, after saying what goes with it.
class DeleteAccountRow extends StatelessWidget {
  const DeleteAccountRow({super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return ListTile(
      leading: const Icon(Icons.delete_forever_outlined, color: Colors.red),
      title: Text(isArabic ? 'حذف الحساب' : 'Delete Account', style: const TextStyle(color: Colors.red)),
      onTap: () => _ask(context),
    );
  }

  Future<void> _ask(BuildContext context) async {
    final sure = await showDialog<bool>(context: context, builder: (_) => const _DeleteAccountDialog());
    if (sure != true || !context.mounted) return;

    final app = appOf(context);
    try {
      await app.read(settingsRepositoryProvider).deleteAccount();
      await app.read(authProvider.notifier).logout();
    } catch (e) {
      if (context.mounted) showFriendlyError(context, e);
    }
  }
}

class _DeleteAccountDialog extends ConsumerWidget {
  const _DeleteAccountDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final packages = ref.watch(activePackagesProvider);
    final left = packages.valueOrNull?.fold<int>(0, (sum, p) => sum + p.remainingSessions);
    return AlertDialog(
      title: Text(isArabic ? 'حذف الحساب' : 'Delete Account', style: const TextStyle(color: Colors.red)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (left != 0) ...[
            Text(_sessionsLost(left, isArabic), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
          ],
          Text(isArabic
              ? 'الحساب هيتقفل دلوقتي ومش هيرجع تاني، والحصص الجاية هتتلغي. مسح البيانات القديمة كمان بيتطلب من الجيم.'
              : 'Your account closes now and cannot be opened again, and your coming sessions are cancelled. '
                  'To have your old data erased as well, ask the gym.'),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(isArabic ? 'إلغاء' : 'Cancel')),
        TextButton(
          onPressed: packages.isLoading ? null : () => Navigator.pop(context, true),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: Text(isArabic ? 'حذف نهائياً' : 'Delete Forever'),
        ),
      ],
    );
  }

  /// [left] is null while the packages are not known: then only what is true of anybody is said.
  String _sessionsLost(int? left, bool isArabic) {
    if (left == null) {
      return isArabic
          ? 'أي حصص باقية في باقتك هتضيع مع الحساب. الأحسن مكالمة للاستقبال الأول.'
          : 'Any sessions left in your package are lost with the account. Better call reception first.';
    }
    return isArabic
        ? 'باقي ${sessionsAr(left)} في باقتك وهتضيع مع الحساب. الأحسن مكالمة للاستقبال الأول.'
        : 'You have ${left == 1 ? '1 session' : '$left sessions'} left, lost with the account. '
            'Better call reception first.';
  }
}
