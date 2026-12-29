import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_refresh.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../members/presentation/widgets/current_coach.dart';
import '../../data/package_corrections.dart';
import '../../data/package_payments.dart';
import '../package_numbers.dart';
import '../widgets/money_fields.dart';
import 'correction_reason.dart';
import 'package_correction_texts.dart';

/// Cancels what is left of a package sold by mistake, after saying exactly what will happen.
Future<void> showCancelPackage(BuildContext context, SessionPackageModel package) =>
    showDialog<void>(context: context, builder: (_) => _CancelPackageDialog(package: package));

class _CancelPackageDialog extends ConsumerStatefulWidget {
  final SessionPackageModel package;

  const _CancelPackageDialog({required this.package});

  @override
  ConsumerState<_CancelPackageDialog> createState() => _CancelPackageDialogState();
}

class _CancelPackageDialogState extends ConsumerState<_CancelPackageDialog> with SavesOnce {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: plainAmount(widget.package.suggestedGiveBack));
  final _reason = TextEditingController();
  String _method = 'Cash';
  MoneyTyped? _sent;
  String? _error;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  String _t(String ar, String en) => _isArabic ? ar : en;

  /// Its numbers as they are now: a coach may record a session while this window is open.
  SessionPackageModel get _package {
    final fresh = ref.read(memberAllPackagesProvider(widget.package.memberId)).valueOrNull;
    final now = fresh?.where((p) => p.id == widget.package.id).firstOrNull;
    return now == null || now.isCancelled ? widget.package : now;
  }

  double get _paid => _package.paidAmount ?? 0;
  double get _givenBack => _paid > 0 ? PackageNumbers.price(_amount.text) ?? 0 : 0;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _cancel() async {
    final package = _package;
    final money = _givenBack > 0 ? _sent = MoneyTyped.keep(_sent, _givenBack, _method) : null;
    final desk = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final done = _t('الباقي من الباقة اتلغى', 'The rest of the package was cancelled');
    final isArabic = _isArabic;
    setState(() => _error = null);
    try {
      await cancelPackage(ref.read(apiClientProvider), package.id,
          (reason: _reason.text.trim(), givenBack: money, sessionsLeft: package.remainingSessions));
      closeSelf();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (mounted) setState(() => _error = staffErrorText(e, isArabic: isArabic));
    } finally {
      // Also after a failure: it may be done although its answer was lost, or the numbers changed.
      refreshPackageMoney(desk, package);
    }
  }

  void _press() {
    if (_form.currentState!.validateInView()) saveOnce(_cancel);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(memberAllPackagesProvider(widget.package.memberId));
    return staysWhileSaving(AlertDialog(
      scrollable: true,
      title: Text(_t('إلغاء الباقي من الباقة؟', 'Cancel the rest of the package?')),
      content: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ..._whatWillHappen(),
          if (_paid > 0) ..._moneyFields(),
          const SizedBox(height: 16),
          CorrectionReason(controller: _reason, usual: _usual, enabled: !isSaving),
          if (_error case final error?) FormProblem(error, key: const ValueKey('cancel-error')),
        ]),
      ),
      actions: [
        TextButton(onPressed: isSaving ? null : closeSelf, child: Text(_t('رجوع', 'Back'))),
        FilledButton(
          key: const ValueKey('cancel-package-confirm'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: AppColors.white),
          onPressed: isSaving ? null : _press,
          child: Text(_t('الغي الباقي', 'Cancel the rest')),
        ),
      ],
    ));
  }

  List<String> get _usual => _isArabic
      ? const ['باقة غير المطلوبة', 'اتسجلت لعضو تاني', 'اتسجلت مرتين']
      : const ['Not the package asked for', 'Recorded for another member', 'Recorded twice'];

  List<Widget> _whatWillHappen() => [
        Text(_package.cancelQuestion(isArabic: _isArabic),
            key: const ValueKey('cancel-question'), style: const TextStyle(fontWeight: FontWeight.w700)),
        if (_package.cancelNumbers(isArabic: _isArabic) case final numbers?) ...[const SizedBox(height: 8), Text(numbers)],
        const SizedBox(height: 8),
        Text(_t('هيوصل خبر للعضو والكابتن.', 'The member and the coach are told.'), style: Theme.of(context).textTheme.bodySmall),
      ];

  List<Widget> _moneyFields() => [
        const SizedBox(height: 16),
        TextFormField(
          key: const ValueKey('give-back-amount'),
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: _t('المبلغ اللي هيرجع للعضو (ج.م)', 'Amount to give back (EGP)')),
          validator: _checkAmount,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 6),
        Text(_package.afterGivingBack(_givenBack, isArabic: _isArabic), key: const ValueKey('after-giving-back')),
        if (_givenBack > 0) ...[
          const SizedBox(height: 12),
          MethodField(
              value: _method,
              isArabic: _isArabic,
              label: _t('هيرجع إزاي', 'How it is given back'),
              onChanged: (v) => setState(() => _method = v)),
        ],
      ];

  /// 0 is an answer: nothing goes back.
  String? _checkAmount(String? text) {
    final typed = (text ?? '').trim();
    final amount = typed.isEmpty ? 0.0 : PackageNumbers.price(typed);
    if (amount == null || amount < 0) return _t('اكتب المبلغ', 'Type the amount');
    if (amount <= _paid) return null;
    return _t('اتدفع ${moneyText(_paid, isArabic: true)} بس', 'Only ${moneyText(_paid, isArabic: false)} was paid');
  }
}
