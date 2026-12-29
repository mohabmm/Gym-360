import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_refresh.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../data/package_payments.dart';
import '../package_numbers.dart';
import 'money_fields.dart';

/// Puts right a payment written down wrongly: another amount or method, or no money at all. [most]
/// is the largest sum it could have been.
Future<void> showCorrectPayment(BuildContext context, SessionPackageModel package, PackagePayment payment, {required double most}) =>
    showDialog<void>(context: context, builder: (_) => _CorrectPaymentDialog(package: package, payment: payment, most: most));

class _CorrectPaymentDialog extends ConsumerStatefulWidget {
  final SessionPackageModel package;
  final PackagePayment payment;
  final double most;

  const _CorrectPaymentDialog({required this.package, required this.payment, required this.most});

  @override
  ConsumerState<_CorrectPaymentDialog> createState() => _CorrectPaymentDialogState();
}

class _CorrectPaymentDialogState extends ConsumerState<_CorrectPaymentDialog> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: plainAmount(widget.payment.amount.abs()));
  final _reason = TextEditingController();
  late String _method = widget.payment.method;
  bool _neverPaid = false;
  MoneyTyped? _sent;
  bool _busy = false;
  String? _error;

  /// Money the gym gave back of a cancelled package.
  bool get _wentBack => widget.payment.amount < 0;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  MoneyTyped? _instead() =>
      _neverPaid ? null : _sent = MoneyTyped.keep(_sent, PackageNumbers.price(_amount.text)!, _method);

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final desk = ProviderScope.containerOf(context, listen: false);
    final isArabic = _isArabic;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await correctPackagePayment(ref.read(apiClientProvider), (widget.package.id, widget.payment.id),
          reason: _reason.text.trim(), instead: _instead());
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = staffErrorText(e, isArabic: isArabic));
    } finally {
      refreshPackageMoney(desk, widget.package);
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _title {
    final money = moneyText(widget.payment.amount.abs(), isArabic: _isArabic);
    if (_wentBack) return _isArabic ? 'تصليح مبلغ رجع للعضو: $money' : 'Correct $money given back';
    return _isArabic ? 'تصليح دفعة $money' : 'Correct a payment of $money';
  }

  String get _neverText => _wentBack
      ? (_isArabic ? 'الفلوس دي ما رجعتش للعضو' : 'This money was never given back')
      : (_isArabic ? 'الفلوس دي ما اتدفعتش' : 'This money was never paid');

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_busy,
        child: AlertDialog(
          title: Text(_title),
          content: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 8),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: _fields()),
            ),
          ),
          actions: [
            TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: Text(_isArabic ? 'رجوع' : 'Back')),
            FilledButton(
              key: const ValueKey('save-correction'),
              onPressed: _busy ? null : _save,
              child: Text(_isArabic ? 'احفظ التصليح' : 'Save'),
            ),
          ],
        ),
      );

  List<Widget> _fields() => [
        SwitchListTile(
          key: const ValueKey('never-paid'),
          contentPadding: EdgeInsets.zero,
          value: _neverPaid,
          title: Text(_neverText),
          onChanged: (v) => setState(() => _neverPaid = v),
        ),
        if (!_neverPaid) ...[
          AmountField(
              controller: _amount,
              most: widget.most,
              isArabic: _isArabic,
              label: _wentBack ? (_isArabic ? 'المبلغ اللي رجع للعضو (ج.م)' : 'Amount given back (EGP)') : null),
          const SizedBox(height: 12),
          MethodField(value: _method, isArabic: _isArabic, onChanged: (v) => setState(() => _method = v)),
        ],
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('correct-reason'),
          controller: _reason,
          maxLength: 200,
          decoration: InputDecoration(labelText: _isArabic ? 'السبب' : 'Reason', hintText: _isArabic ? 'مثلًا: المبلغ اتكتب غلط' : 'e.g. wrong amount'),
          validator: (v) => (v ?? '').trim().isEmpty ? (_isArabic ? 'اكتب السبب' : 'Write the reason') : null,
        ),
        if (_error case final error?)
          Text(error, key: const ValueKey('correct-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ];
}
