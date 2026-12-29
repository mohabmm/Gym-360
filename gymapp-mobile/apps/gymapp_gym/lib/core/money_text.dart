import 'package:intl/intl.dart';

String _amount(double amount) => NumberFormat(amount == amount.roundToDouble() ? '#,##0' : '#,##0.00', 'en').format(amount);

/// «1,800.50 ج.م» / "EGP 1,800.50": to the piaster, never rounded to another sum.
String moneyText(double amount, {required bool isArabic}) => isArabic ? '${_amount(amount)} ج.م' : 'EGP ${_amount(amount)}';

/// An amount in a list of payments: one below zero is money the gym gave back.
String givenBackText(double amount, {required bool isArabic}) {
  if (amount >= 0) return moneyText(amount, isArabic: isArabic);
  final money = moneyText(-amount, isArabic: isArabic);
  return isArabic ? 'رجع للعضو $money' : '$money given back';
}

/// The amount as it is typed in a box: "1800.50", "1800".
String plainAmount(double amount) => _amount(amount).replaceAll(',', '');
