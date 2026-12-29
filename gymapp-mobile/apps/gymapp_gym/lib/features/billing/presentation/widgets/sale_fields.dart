import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../sale_draft.dart';
import 'assign_package_sections.dart';
import 'money_fields.dart';

/// The last choice in the list of packages: the sessions and the price are typed.
String anotherSizeText(bool isArabic) => isArabic ? 'عدد وسعر تاني' : 'Another number and price';

/// «باقة 8 حصص · 3,200 ج.م» for a list of choices.
String templateLine(SessionPackageTemplateModel t, {required bool isArabic}) {
  final name = isArabic && (t.nameAr ?? '').isNotEmpty ? t.nameAr! : packageDisplayName(t.name, isArabic);
  return '$name · ${moneyText(t.totalPrice, isArabic: isArabic)}';
}

/// The number of sessions and, unless it is the free trial, their price.
class TypedSaleFields extends StatelessWidget {
  final AssignTrainerDraft draft;
  final bool isArabic;
  final VoidCallback onChanged;

  const TypedSaleFields({super.key, required this.draft, required this.isArabic, required this.onChanged});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _sessions(),
        if (!draft.isTrial) ...[const SizedBox(height: 12), _price()],
      ]);

  Widget _sessions() => TextFormField(
        key: const ValueKey('assign-sessions'),
        controller: draft.sessions,
        keyboardType: TextInputType.number,
        // Western or Arabic-Indic digits (digitsOnly would drop ١٢ as it is typed).
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩]'))],
        decoration: InputDecoration(
          labelText: isArabic ? 'عدد الحصص' : 'Number of sessions',
          hintText: draft.isTrial ? (isArabic ? 'من 1 إلى 20' : '1 to 20') : (isArabic ? 'من 1 إلى 100' : '1 to 100'),
        ),
        validator: (v) => validateSessionCount(v, isTrial: draft.isTrial, isArabic: isArabic),
        onChanged: (_) => onChanged(),
      );

  Widget _price() => TextFormField(
        key: const ValueKey('assign-price'),
        controller: draft.price,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: isArabic ? 'السعر الإجمالي (ج.م)' : 'Total price (EGP)',
          hintText: isArabic ? 'اتركه فارغًا لحصص مجانية' : 'Leave blank for free sessions',
        ),
        validator: (v) => validatePrice(v, isArabic: isArabic),
        onChanged: (_) => onChanged(),
      );
}

/// How the price was paid: all of it, a part now and the rest later, or not yet.
class SalePaymentFields extends StatelessWidget {
  final AssignTrainerDraft draft;
  final bool isArabic;
  final VoidCallback onChanged;

  const SalePaymentFields({super.key, required this.draft, required this.isArabic, required this.onChanged});

  void _update(void Function() change) {
    change();
    onChanged();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PaidByField(value: draft.paymentMethod, isArabic: isArabic, onChanged: (v) => _update(() => draft.paymentMethod = v)),
        if (draft.paymentMethod != null) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            _howMuch(isArabic ? 'دفع المبلغ كله' : 'Paid in full', part: false),
            _howMuch(isArabic ? 'دفع جزء' : 'Paid a part', part: true),
          ]),
          if (draft.isPart) ...[
            const SizedBox(height: 8),
            AmountField(controller: draft.received, most: draft.totalPrice ?? 0, isArabic: isArabic, onChanged: onChanged),
            if (draft.partReceived case final part? when part < (draft.totalPrice ?? 0))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: StepHint(isArabic
                    ? 'الباقي ${moneyText(draft.totalPrice! - part, isArabic: true)}، ويتسجل من صفحة العضو لما يوصل.'
                    : '${moneyText(draft.totalPrice! - part, isArabic: false)} is left; write it down on the member page when it comes.'),
              ),
          ],
        ],
      ]);

  Widget _howMuch(String text, {required bool part}) => ChoiceChip(
        key: ValueKey(part ? 'paid-part' : 'paid-all'),
        label: Text(text),
        selected: draft.isPart == part,
        onSelected: (_) => _update(() => draft.isPart = part),
      );
}

/// "Paid: Cash", with the part received when it is not all of it; for the confirm question.
String saleMoneyText(AssignTrainerDraft draft, {required bool isArabic}) {
  if (draft.isTrial) return isArabic ? 'تجربة مجانية' : 'Free trial';
  if (draft.isGift) return isArabic ? 'من غير سعر: حصص هدية' : 'No price: the sessions are a gift';
  final how = paidByText(draft.paymentMethod, isArabic: isArabic);
  final part = draft.partReceived;
  if (part == null) return how;
  return isArabic ? '$how · ${moneyText(part, isArabic: true)} دلوقتي' : '$how · ${moneyText(part, isArabic: false)} now';
}

/// An empty price is a gift only when the desk says so: the sessions went in free without a word.
Future<bool> confirmGift(BuildContext context) async {
  final isArabic = Localizations.localeOf(context).languageCode == 'ar';
  final answer = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(isArabic ? 'من غير سعر؟' : 'No price?'),
      content: Text(isArabic
          ? 'خانة السعر فاضية. الحصص دي هتتسجل هدية، ومش هيتكتب عليها أي فلوس.'
          : 'The price is empty. These sessions will be saved as a gift, with no money written down.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: Text(isArabic ? 'أكتب السعر' : 'Type the price')),
        FilledButton(
          key: const ValueKey('confirm-gift'),
          onPressed: () => Navigator.of(dialog).pop(true),
          child: Text(isArabic ? 'أيوه، هدية' : 'Yes, a gift'),
        ),
      ],
    ),
  );
  return answer ?? false;
}
