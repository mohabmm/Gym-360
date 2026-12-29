import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/providers.dart';
import '../../../members/presentation/widgets/current_coach.dart' show isRunningPackage;

/// Whether this person may cancel a wrong sale or take a session back: the manager and the owner
/// always, the reception while the gym's switch is on (it is, unless the gym turns it off).
final mayCorrectProvider = Provider.autoDispose<bool>((ref) =>
    ref.watch(staffRoleProvider) != AppConstants.roleReceptionist ||
    ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptDeskCorrections)));

/// What the desk is told before it cancels the rest of a package, and after it.
extension PackageCorrectionTexts on SessionPackageModel {
  double get _taken => takenValue ?? 0;
  double get _paid => paidAmount ?? 0;

  /// A running package on a server that can put it right (an older one does not say what is due).
  bool get canBeCorrected => amountDue != null && !isCancelled && isRunningPackage(this, DateTime.now());

  /// What goes back when nothing else was agreed: what was paid, without the sessions taken.
  double get suggestedGiveBack => max(0, _paid - _taken);

  /// «هيتلغي 7 حصص، والـ3 اللي اتاخدوا يفضلوا محسوبين.»
  String cancelQuestion({required bool isArabic}) {
    final taken = takenSessions;
    if (isArabic) {
      final cancelled = 'هيتلغي ${sessionsAr(remainingSessions)}';
      return switch (taken) {
        <= 0 => '$cancelled، يعني الباقة كلها. مفيش ولا حصة اتاخدت منها.',
        1 => '$cancelled، والحصة اللي اتاخدت تفضل محسوبة.',
        2 => '$cancelled، والحصتين اللي اتاخدوا يفضلوا محسوبين.',
        _ => '$cancelled، والـ$taken اللي اتاخدوا يفضلوا محسوبين.',
      };
    }
    final cancelled = '$remainingSessions ${remainingSessions == 1 ? 'session' : 'sessions'} will be cancelled';
    return taken <= 0
        ? '$cancelled: the whole package. None of it was used.'
        : '$cancelled. The $taken already taken ${taken == 1 ? 'stays' : 'stay'} counted.';
  }

  /// «اتدفع 2,000 ج.م، وثمن اللي اتاخد 600 ج.م»; null when there is no money in it.
  String? cancelNumbers({required bool isArabic}) {
    if ((totalPrice?.amount ?? 0) <= 0) return null;
    String money(double amount) => moneyText(amount, isArabic: isArabic);
    if (moneyState == 'NotRecorded') {
      return isArabic
          ? 'مفيش دفعة مسجلة على الباقة دي. لو فيه فلوس اتدفعت، سجّلها الأول من «استلمت الفلوس».'
          : 'No payment is recorded for this package. If money was paid, record it first with "Received the money".';
    }
    return isArabic
        ? 'اتدفع ${money(_paid)}، وثمن الحصص اللي اتاخدت ${money(_taken)}.'
        : 'Paid ${money(_paid)}. The sessions taken are worth ${money(_taken)}.';
  }

  /// How the account stands once [givenBack] is handed over. More than what is the member's is the gym's
  /// own gift; an older server went on calling it money the member owes.
  String afterGivingBack(double givenBack, {required bool isArabic}) {
    final gift = forgivenAmount == null ? 0.0 : max(0.0, givenBack - suggestedGiveBack);
    final stands = balanceText(_taken - _paid + givenBack - gift, isArabic: isArabic);
    return gift > 0 ? '${_giftText(gift, isArabic: isArabic)}. $stands' : stands;
  }

  /// «اترجّع 1,400 ج.م · نهى سمير» and «السبب: …», under the line everybody sees.
  List<String> cancelledDetails({required bool isArabic}) => [
        [
          if ((givenBackAmount ?? 0) > 0)
            isArabic ? 'اترجّع ${moneyText(givenBackAmount!, isArabic: true)}' : '${moneyText(givenBackAmount!, isArabic: false)} given back',
          if (_name(cancelledByName) case final name?) name,
        ].join(' · '),
        if ((forgivenAmount ?? 0) > 0) _giftText(forgivenAmount!, isArabic: isArabic),
        if (takenSessions > 0)
          isArabic ? 'اللي اتاخد ومحسوب: ${sessionsAr(takenSessions)}' : 'Taken and counted: $takenSessions',
        if ((cancelReason ?? '').trim().isNotEmpty) isArabic ? 'السبب: ${cancelReason!.trim()}' : 'Reason: ${cancelReason!.trim()}',
      ].where((line) => line.isNotEmpty).toList();

  /// «السعر اتصلّح من 2,000 لـ 1,800 ج.م · نهى سمير · 29 ديسمبر · السبب: …»; null when it never was.
  String? priceCorrectedText({required bool isArabic}) {
    final before = priceBefore;
    if (before == null) return null;
    final now = moneyText(totalPrice?.amount ?? 0, isArabic: isArabic);
    final reason = (priceCorrectionReason ?? '').trim();
    return [
      isArabic
          ? 'السعر اتصلّح: كان ${moneyText(before, isArabic: true)} وبقى $now'
          : 'Price corrected: it was ${moneyText(before, isArabic: false)}, now $now',
      if (_name(priceCorrectedByName) case final name?) name,
      if (priceCorrectedAt case final day?) correctionDay(day, isArabic: isArabic),
      if (reason.isNotEmpty) isArabic ? 'السبب: $reason' : 'Reason: $reason',
    ].join(' · ');
  }
}

String _giftText(double gift, {required bool isArabic}) {
  final money = moneyText(gift, isArabic: isArabic);
  return isArabic ? 'الجيم اتنازل عن $money من ثمن الحصص اللي اتاخدت' : 'The gym let $money of the sessions taken go';
}

String? _name(String? name) => (name ?? '').trim().isEmpty ? null : asName(name!.trim());

/// Who still has money with whom: [owed] above zero is for the gym, below zero for the member.
String balanceText(double owed, {required bool isArabic}) {
  if (owed.abs() < 0.01) return isArabic ? 'الحساب خالص' : 'The account is settled';
  final money = moneyText(owed.abs(), isArabic: isArabic);
  if (owed > 0) return isArabic ? 'فاضل للجيم $money' : '$money still owed to the gym';
  return isArabic ? 'فاضل للعضو $money' : '$money still owed to the member';
}

/// What was put right on a package, always on its card: the cancelled rest or the corrected price.
class PackageCorrectionLines extends StatelessWidget {
  final SessionPackageModel package;

  const PackageCorrectionLines(this.package, {super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final small = Theme.of(context).textTheme.bodySmall;
    final price = package.priceCorrectedText(isArabic: isArabic);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (package.isCancelled) ...[
        Text(
          cancelledRestText(package, isArabic: isArabic),
          key: ValueKey('cancelled-${package.id}'),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.warning, fontWeight: FontWeight.w700),
        ),
        for (final line in package.cancelledDetails(isArabic: isArabic)) Text(line, style: small),
      ],
      if (price != null) Text(price, key: ValueKey('price-corrected-${package.id}'), style: small),
    ]);
  }
}
