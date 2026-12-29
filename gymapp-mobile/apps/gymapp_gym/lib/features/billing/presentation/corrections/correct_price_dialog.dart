import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_refresh.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../data/package_corrections.dart';
import '../package_numbers.dart';
import 'correction_reason.dart';

/// Puts right only the price of a package: the package and its sessions go on.
Future<void> showCorrectPrice(BuildContext context, SessionPackageModel package) =>
    showDialog<void>(context: context, builder: (_) => _CorrectPriceDialog(package: package));

class _CorrectPriceDialog extends ConsumerStatefulWidget {
  final SessionPackageModel package;

  const _CorrectPriceDialog({required this.package});

  @override
  ConsumerState<_CorrectPriceDialog> createState() => _CorrectPriceDialogState();
}

class _CorrectPriceDialogState extends ConsumerState<_CorrectPriceDialog> with SavesOnce {
  final _form = GlobalKey<FormState>();
  late final _price = TextEditingController(text: plainAmount(widget.package.totalPrice?.amount ?? 0));
  final _reason = TextEditingController();
  String? _error;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  String _t(String ar, String en) => _isArabic ? ar : en;

  @override
  void dispose() {
    _price.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final desk = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final done = _t('السعر اتصلّح', 'The price was corrected');
    final isArabic = _isArabic;
    setState(() => _error = null);
    try {
      await correctPackagePrice(ref.read(apiClientProvider), widget.package.id,
          price: PackageNumbers.price(_price.text)!, reason: _reason.text.trim());
      closeSelf();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (mounted) setState(() => _error = staffErrorText(e, isArabic: isArabic));
    } finally {
      refreshPackageMoney(desk, widget.package);
    }
  }

  /// Less than what was paid is a wrong payment, or a package to cancel; not a wrong price.
  String? _check(String? text) {
    final price = PackageNumbers.price(text ?? '');
    final paid = widget.package.paidAmount ?? 0;
    if (price == null || price <= 0) return _t('اكتب السعر', 'Type the price');
    if (price == widget.package.totalPrice?.amount) return _t('ده السعر المكتوب دلوقتي', 'This is the price written now');
    if (price >= paid) return null;
    return _t('اتدفع ${moneyText(paid, isArabic: true)}. لو الدفعة هي اللي غلط، صلّحها الأول من المدفوعات.',
        '${moneyText(paid, isArabic: false)} was paid. If the payment is wrong, correct it first in the payments.');
  }

  @override
  Widget build(BuildContext context) => staysWhileSaving(AlertDialog(
        scrollable: true,
        title: Text(_t('تصليح سعر الباقة', "Correct the package's price")),
        content: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(_t('الحصص زي ما هي، والسعر القديم يفضل مكتوب على الباقة.', 'The sessions stay as they are, and the first price stays written on the package.')),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('right-price'),
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: _t('السعر الصح للباقة كلها (ج.م)', 'The right price of the whole package (EGP)'), errorMaxLines: 3),
              validator: _check,
            ),
            const SizedBox(height: 16),
            CorrectionReason(
              controller: _reason,
              usual: _isArabic ? const ['السعر اتكتب غلط', 'خصم اتفقنا عليه'] : const ['Typed wrong', 'An agreed discount'],
              enabled: !isSaving,
            ),
            if (_error case final error?) FormProblem(error, key: const ValueKey('price-error')),
          ]),
        ),
        actions: [
          TextButton(onPressed: isSaving ? null : closeSelf, child: Text(_t('رجوع', 'Back'))),
          FilledButton(
            key: const ValueKey('save-price'),
            onPressed: isSaving ? null : () => _form.currentState!.validateInView() ? saveOnce(_save) : null,
            child: Text(_t('احفظ السعر', 'Save the price')),
          ),
        ],
      ));
}
