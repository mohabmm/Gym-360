import 'package:flutter/material.dart';

import '../../../../core/desk_ui.dart';
import '../sale_draft.dart' show kAssignPaymentMethods;
import '../package_numbers.dart';

/// How much was received, in Western or Arabic digits; more than [most] is a typing mistake.
class AmountField extends StatelessWidget {
  final TextEditingController controller;
  final double most;
  final bool isArabic;
  final VoidCallback? onChanged;

  /// Another title than "amount received", for money that goes back.
  final String? label;

  const AmountField({super.key, required this.controller, required this.most, required this.isArabic, this.onChanged, this.label});

  String? _check(String? text) {
    final amount = PackageNumbers.price(text ?? '');
    if (amount == null || amount <= 0) return isArabic ? 'اكتب المبلغ' : 'Type the amount';
    if (amount <= most) return null;
    return isArabic ? 'الباقي ${moneyText(most, isArabic: true)} بس' : 'Only ${moneyText(most, isArabic: false)} is left';
  }

  @override
  Widget build(BuildContext context) => TextFormField(
        key: const ValueKey('received-amount'),
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label ?? (isArabic ? 'المبلغ اللي اتدفع (ج.م)' : 'Amount received (EGP)')),
        validator: _check,
        onChanged: (_) => onChanged?.call(),
      );
}

/// How the money was received.
class MethodField extends StatelessWidget {
  final String value;
  final bool isArabic;
  final ValueChanged<String> onChanged;

  /// Another title than "payment method", for money that goes back.
  final String? label;

  const MethodField({super.key, required this.value, required this.isArabic, required this.onChanged, this.label});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        key: const ValueKey('received-method'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label ?? (isArabic ? 'طريقة الدفع' : 'Payment method')),
        items: [
          for (final MapEntry(key: method, value: (ar, en)) in kAssignPaymentMethods.entries)
            DropdownMenuItem(value: method, child: Text(isArabic ? ar : en)),
        ],
        onChanged: (v) => onChanged(v ?? value),
      );
}

/// «نقدي» / "Cash" for a method as the server names it.
String methodText(String method, {required bool isArabic}) {
  final names = kAssignPaymentMethods[method];
  if (names == null) return method;
  return isArabic ? names.$1 : names.$2;
}
