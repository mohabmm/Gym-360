import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/desk_ui.dart';

String _number(double amount) => moneyText(amount, isArabic: false).substring('EGP '.length);

/// What was paid of a package's price, as the server says it. An older server says nothing, and a
/// package nobody wrote anything about (`NotRecorded`) may well be paid, so it is not called a debt.
extension PackageMoney on SessionPackageModel {
  double get _price => totalPrice?.amount ?? 0;
  double get _paid => paidAmount ?? 0;

  bool get isOwed => moneyState == 'PartPaid' || moneyState == 'NotPaid';

  /// It has a price and the server says what became of it: there is an account to open.
  bool get hasAccount => _price > 0 && moneyState != null;

  double get leftToPay => _paid >= _price ? 0 : _price - _paid;

  /// «مدفوع 1,000 من 3,000 ج.م»; null when the server does not say.
  String? moneyText({required bool isArabic}) => switch (moneyState) {
        'Free' => isTrial ? (isArabic ? 'تجربة مجانية' : 'Free trial') : (isArabic ? 'من غير سعر (هدية)' : 'No price (a gift)'),
        'Paid' => isArabic ? 'مدفوعة بالكامل' : 'Paid in full',
        'PartPaid' => isArabic
            ? 'مدفوع ${_number(_paid)} من ${_number(_price)} ج.م'
            : 'Paid ${_number(_paid)} of EGP ${_number(_price)}',
        'NotPaid' => isArabic ? 'لسه ما اتدفعش (${_number(_price)} ج.م)' : 'Not paid yet (EGP ${_number(_price)})',
        'NotRecorded' => isArabic ? 'مفيش دفعة مسجلة' : 'No payment recorded',
        _ => null,
      };

  /// What to ask once before more money than is left is taken for it; null when there is nothing to ask.
  String? overpaidQuestion(double amount, {required bool isArabic}) {
    if (moneyState == null || amount <= leftToPay) return null;
    if (leftToPay == 0) {
      return isArabic ? 'الباقة دي مدفوعة بالكامل. تسجّل ${_number(amount)} ج.م كمان؟' : 'This package is paid in full. Record EGP ${_number(amount)} more?';
    }
    return isArabic
        ? 'فاضل ${_number(leftToPay)} ج.م بس على الباقة دي. تسجّل ${_number(amount)} ج.م؟'
        : 'Only EGP ${_number(leftToPay)} is left to pay for this package. Record EGP ${_number(amount)}?';
  }
}

/// What is still to come for all of these packages.
double totalOwed(Iterable<SessionPackageModel> packages) =>
    packages.where((p) => p.isOwed).fold(0, (sum, p) => sum + p.leftToPay);

/// The money line of a package in a list: marked while money is still to come.
class PackageMoneyLine extends StatelessWidget {
  final SessionPackageModel package;

  const PackageMoneyLine(this.package, {super.key});

  @override
  Widget build(BuildContext context) {
    final text = package.moneyText(isArabic: Localizations.localeOf(context).languageCode == 'ar');
    if (text == null) return const SizedBox.shrink();
    return package.isOwed
        ? DeskPill(text, color: AppColors.warning, icon: Icons.payments_outlined)
        : Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.grey500));
  }
}

/// Asks once before more money than the package has left to pay; true when it may be recorded.
Future<bool> confirmPackagePayment(BuildContext context, SessionPackageModel? package, double amount) async {
  final isArabic = Localizations.localeOf(context).languageCode == 'ar';
  final question = package?.overpaidQuestion(amount, isArabic: isArabic);
  if (question == null) return true;
  final answer = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      content: Text(question),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: Text(isArabic ? 'رجوع' : 'Back')),
        FilledButton(onPressed: () => Navigator.of(dialog).pop(true), child: Text(isArabic ? 'سجّل برضه' : 'Record it anyway')),
      ],
    ),
  );
  return answer ?? false;
}
