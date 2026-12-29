import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../billing/presentation/package_money.dart';
import 'current_coach.dart';

/// Asks before a member is removed, and says what is still open: sessions they paid for and money
/// still to come. It used to say only "this cannot be undone", which is not even so: adding the same
/// phone again brings the packages back.
class RemoveMemberQuestion extends ConsumerWidget {
  final String memberId;

  const RemoveMemberQuestion({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return AlertDialog(
      title: Text(isArabic ? 'حذف العضو؟' : 'Remove this member?'),
      content: Text([..._stillOpen(ref, isArabic), _whatHappens(isArabic)].join('\n\n')),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(isArabic ? 'إلغاء' : 'Cancel')),
        TextButton(
          key: const ValueKey('confirm-remove-member'),
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: Text(isArabic ? 'حذف' : 'Remove'),
        ),
      ],
    );
  }

  static String _whatHappens(bool isArabic) => isArabic
      ? 'الاسم هيتشال من قايمة الأعضاء. لو نفس الرقم اتضاف تاني، الباقات بترجع معاه.'
      : 'They leave the members list. Added again with the same phone, their packages come back.';

  List<String> _stillOpen(WidgetRef ref, bool isArabic) {
    if (!ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackages))) return const [];
    final packages = ref.watch(memberAllPackagesProvider(memberId)).valueOrNull ?? const <SessionPackageModel>[];
    final now = DateTime.now();
    final sessions = packages.where((p) => isRunningPackage(p, now)).fold(0, (sum, p) => sum + p.remainingSessions);
    final owed = totalOwed(packages);
    final money = moneyText(owed, isArabic: isArabic);
    return [
      if (sessions > 0)
        isArabic ? 'لسه باقي ${sessionsAr(sessions)}.' : '$sessions ${sessions == 1 ? 'session is' : 'sessions are'} still left.',
      if (owed > 0)
        isArabic
            ? 'لسه باقي $money ماتدفعوش. هيفضلوا في «عليهم فلوس» بعد الحذف.'
            : '$money is still to be paid. It stays under “Still owe” after this.',
    ];
  }
}
