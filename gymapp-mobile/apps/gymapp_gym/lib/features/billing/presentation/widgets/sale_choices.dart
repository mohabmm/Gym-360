import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../members/presentation/widgets/current_coach.dart';
import '../package_money.dart';

/// A choice below the gym's packages: another number and price, or the free trial.
class OtherSaleCard extends StatelessWidget {
  final String title;
  final String? hint;
  final bool selected;
  final VoidCallback onTap;

  const OtherSaleCard({super.key, required this.title, this.hint, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      color: selected ? accent.withValues(alpha: 0.05) : null,
      border: Border.all(color: selected ? accent : AppColors.grey200, width: selected ? 2 : 1),
      child: Row(children: [
        Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked, color: selected ? accent : AppColors.grey400),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            if (hint case final text?)
              Text(text, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500)),
          ]),
        ),
      ]),
    );
  }
}

/// What the member still owes for packages bought before, said while the next one is sold.
class StillOwesNote extends ConsumerWidget {
  final String memberId;
  final bool isArabic;

  const StillOwesNote({super.key, required this.memberId, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owed = totalOwed(ref.watch(memberAllPackagesProvider(memberId)).valueOrNull ?? const []);
    if (owed <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: DeskPill(
        isArabic
            ? 'فاضل ${moneyText(owed, isArabic: true)} ما اتدفعوش من باقة قبل كده'
            : '${moneyText(owed, isArabic: false)} is still owed from an earlier package',
        color: AppColors.warning,
        icon: Icons.payments_outlined,
      ),
    );
  }
}
