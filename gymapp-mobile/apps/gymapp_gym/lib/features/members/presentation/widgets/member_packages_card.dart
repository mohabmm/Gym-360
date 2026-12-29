import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../billing/presentation/corrections/package_correction_texts.dart';
import '../../../billing/presentation/corrections/wrong_sale_sheet.dart';
import '../../../billing/presentation/package_money.dart';
import '../../../billing/presentation/widgets/package_money_sheet.dart';
import 'current_coach.dart';

/// Every package the member had, each with its sessions and its money on the same line: «باقي 3 من 4»
/// stood over «باقة 7 حصص مدفوعة بالكامل» and nobody saw that they were two packages.
class MemberPackagesCard extends ConsumerWidget {
  final String memberId;

  const MemberPackagesCard({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return ref.watch(memberAllPackagesProvider(memberId)).when(
          skipError: true,
          skipLoadingOnReload: true,
          data: (packages) => packages.isEmpty ? const SizedBox.shrink() : _card(packages, isArabic),
          loading: () => const SizedBox.shrink(),
          error: (_, __) => DeskLoadFailed(
            isArabic ? 'تعذر تحميل باقات العضو' : "Could not load the member's packages",
            onRetry: () => ref.invalidate(memberAllPackagesProvider(memberId)),
          ),
        );
  }

  Widget _card(List<SessionPackageModel> packages, bool isArabic) => AppCard(
        margin: const EdgeInsets.only(bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DeskSectionLabel(isArabic ? 'الباقات' : 'Packages'),
          for (final (i, p) in packages.indexed) ...[
            if (i > 0) const Divider(height: 20),
            MemberPackageRow(package: p, isArabic: isArabic),
          ],
        ]),
      );
}

/// «باقي 4 حصص من 4», «خلصت 25 ديسمبر» or, where packages end by date, «انتهت مدتها».
String packageStateText(SessionPackageModel p, {required bool isArabic}) {
  if (isRunningPackage(p, DateTime.now())) return sessionsLeftText(p, isArabic: isArabic);
  if (p.remainingSessions > 0) return isArabic ? 'انتهت مدتها' : 'Expired';
  final day = p.finishedAt;
  if (day == null) return isArabic ? 'خلصت' : 'Used up';
  final on = DateFormatter.formatShort(day.toLocal());
  return isArabic ? 'خلصت $on' : 'Used up $on';
}

class MemberPackageRow extends StatelessWidget {
  final SessionPackageModel package;
  final bool isArabic;

  const MemberPackageRow({super.key, required this.package, required this.isArabic});

  String get _name {
    final name = packageDisplayName(package.packageName ?? package.name, isArabic);
    final coach = (package.trainerName ?? '').trim();
    return coach.isEmpty ? name : '$name · ${coachTitle(coach, isArabic: isArabic)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final running = isRunningPackage(package, DateTime.now());
    return Column(key: ValueKey('member-package-${package.id}'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      if (!package.isCancelled)
        Text(
          packageStateText(package, isArabic: isArabic),
          style: theme.textTheme.bodyMedium?.copyWith(color: running ? context.wordsIn(sessionsLeftColor(package)) : context.mutedText),
        ),
      PackageCorrectionLines(package),
      const SizedBox(height: 4),
      PackageMoneyRow(package),
      WrongSaleButton(package),
    ]);
  }
}

/// The money of a package with the way to it: "received the money" while some is still to come,
/// "payments" once it is all paid.
class PackageMoneyRow extends StatelessWidget {
  final SessionPackageModel package;

  const PackageMoneyRow(this.package, {super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    // The button goes under the money where both don't fit: neither is ever cut off.
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          PackageMoneyLine(package),
          if (package.hasAccount)
            TextButton(
              key: ValueKey('package-money-${package.id}'),
              onPressed: () => showPackageMoney(context, package),
              child: Text(package.leftToPay > 0
                  ? (isArabic ? 'استلمت الفلوس' : 'Received the money')
                  : (isArabic ? 'المدفوعات' : 'Payments')),
            ),
        ],
      ),
    );
  }
}
