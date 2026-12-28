import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../billing/presentation/package_money.dart';
import 'current_coach.dart';

/// What the member paid of each package they bought, finished ones too: someone who trained every
/// session and never paid the rest looked like everybody else.
class MemberPackageMoney extends ConsumerWidget {
  final String memberId;

  const MemberPackageMoney({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return ref.watch(memberBoughtPackagesProvider(memberId)).when(
          data: (bought) => _rows(bought.where((p) => p.moneyState != null).toList(), isArabic),
          loading: () => const SizedBox.shrink(),
          error: (_, __) => DeskLoadFailed(
            isArabic ? 'تعذر تحميل باقات العضو' : "Could not load the member's packages",
            onRetry: () => ref.invalidate(memberBoughtPackagesProvider(memberId)),
          ),
        );
  }

  Widget _rows(List<SessionPackageModel> packages, bool isArabic) {
    if (packages.isEmpty) return const SizedBox.shrink();
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        DeskSectionLabel(isArabic ? 'فلوس الباقات' : 'Package payments'),
        for (final p in packages)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(child: Text(packageDisplayName(p.name, isArabic), overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              Flexible(child: PackageMoneyLine(p)),
            ]),
          ),
      ]),
    );
  }
}
