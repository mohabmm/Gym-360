import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../package_money.dart';
import '../widgets/package_money_sheet.dart';
import 'cancel_package_dialog.dart';
import 'correct_price_dialog.dart';
import 'package_correction_texts.dart';

/// On the card of a running package: the way to put a wrong sale right.
class WrongSaleButton extends ConsumerWidget {
  final SessionPackageModel package;

  const WrongSaleButton(this.package, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!package.canBeCorrected || !ref.watch(mayCorrectProvider)) return const SizedBox.shrink();
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        key: ValueKey('wrong-sale-${package.id}'),
        style: TextButton.styleFrom(padding: EdgeInsets.zero),
        onPressed: () => showWrongSale(context, package),
        icon: const Icon(Icons.undo_rounded, size: 18),
        label: Text(isArabic ? 'بيعة غلط؟ إلغاء أو تصليح' : 'Wrong sale? Cancel or correct'),
      ),
    );
  }
}

/// Asks what was wrong first: only a wrong package is cancelled. A free trial has nothing else to be wrong.
Future<void> showWrongSale(BuildContext context, SessionPackageModel package) async {
  if (package.isTrial) return showCancelPackage(context, package);
  final chosen = await showModalBottomSheet<_Wrong>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _WhatWasWrong(package: package),
  );
  if (!context.mounted || chosen == null) return;
  return switch (chosen) {
    _Wrong.package => showCancelPackage(context, package),
    _Wrong.price => showCorrectPrice(context, package),
    _Wrong.payment => showPackageMoney(context, package),
  };
}

enum _Wrong { package, price, payment }

class _WhatWasWrong extends StatelessWidget {
  final SessionPackageModel package;

  const _WhatWasWrong({required this.package});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final price = moneyText(package.totalPrice?.amount ?? 0, isArabic: isArabic);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(isArabic ? 'إيه اللي غلط في البيعة دي؟' : 'What was wrong with this sale?',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ),
        _choice(context, _Wrong.package, Icons.cancel_outlined,
            (isArabic ? 'الباقة نفسها غلط: إلغاء الباقي' : 'The package itself: cancel the rest', package.cancelQuestion(isArabic: isArabic))),
        _choice(context, _Wrong.price, Icons.sell_outlined, (
          isArabic ? 'السعر بس غلط' : 'Only the price',
          isArabic ? 'السعر المكتوب $price. الباقة والحصص زي ما هي.' : 'The price written is $price. The package goes on.',
        )),
        if (package.hasAccount)
          _choice(context, _Wrong.payment, Icons.payments_outlined, (
            isArabic ? 'الدفعة غلط: المبلغ أو الطريقة' : 'The payment: how much or how',
            isArabic ? 'هتفتح المدفوعات، وتصلّح الدفعة من هناك.' : 'Opens the payments, where each one can be corrected.',
          )),
      ]),
    );
  }

  Widget _choice(BuildContext context, _Wrong what, IconData icon, (String, String) titleAndAbout) => ListTile(
        key: ValueKey('wrong-${what.name}'),
        leading: Icon(icon),
        title: Text(titleAndAbout.$1, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(titleAndAbout.$2),
        onTap: () => Navigator.of(context).pop(what),
      );
}
