import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_refresh.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../data/package_corrections.dart';
import '../../data/package_payments.dart';
import '../corrections/package_correction_texts.dart';
import '../package_numbers.dart';
import 'money_fields.dart';
import 'package_account.dart';

/// "I received the money", or "I gave it back" for a cancelled package: the whole of what is left is
/// filled in; a part is typed over it. After it is saved the window says so and the button goes away:
/// it used to wait there with all the rest filled in, and a second press wrote that down as paid too.
class ReceiveMoney extends ConsumerStatefulWidget {
  final PackageAccount account;

  const ReceiveMoney(this.account, {super.key});

  @override
  ConsumerState<ReceiveMoney> createState() => _ReceiveMoneyState();
}

class _ReceiveMoneyState extends ConsumerState<ReceiveMoney> with SavesOnce {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: plainAmount(_account.open));
  String _method = 'Cash';
  MoneyTyped? _sent;
  MoneyNews? _news;

  PackageAccount get _account => widget.account;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  String _t(String ar, String en) => _isArabic ? ar : en;

  String _egp(double amount) => moneyText(amount, isArabic: _isArabic);

  /// Other numbers from the server: the box asks for what is left now, and money of a try whose
  /// answer was lost may turn out to be written down.
  @override
  void didUpdateWidget(ReceiveMoney old) {
    super.didUpdateWidget(old);
    if (old.account.paid == _account.paid) return;
    _amount.text = plainAmount(_account.open);
    if (_sent case final sent? when _account.hasWritten(sent)) {
      _news = MoneySaved(sent, wentBack: old.account.goesBack);
    }
    _sent = null;
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _press() {
    if (_form.currentState!.validateInView()) saveOnce(_send);
  }

  Future<void> _send() async {
    final before = _account;
    final money = _sent = MoneyTyped.keep(_sent, PackageNumbers.price(_amount.text)!, _method);
    final desk = ProviderScope.containerOf(context, listen: false);
    final isArabic = _isArabic;
    setState(() => _news = null);
    MoneyNews news;
    try {
      await _write(money);
      news = MoneySaved(money, wentBack: before.goesBack);
    } catch (e) {
      news = tookMoneyFirst(e) ? const MoneyTooLate() : MoneyNotSaved(staffErrorText(e, isArabic: isArabic));
    }
    // Also after a failure: the money may have been written down although its answer was lost.
    refreshPackageMoney(desk, before.package);
    // What is said next to the button speaks of the new numbers, so they come first.
    if (news is! MoneyNotSaved) await _newNumbers(desk);
    if (mounted) setState(() => _news = news);
  }

  Future<void> _newNumbers(ProviderContainer desk) async {
    try {
      await desk.read(packagePaymentsProvider(_account.package.id).future);
    } catch (_) {
      // The window shows that the payments did not load, and asks again.
    }
  }

  Future<void> _write(MoneyTyped money) {
    final (api, id) = (ref.read(apiClientProvider), _account.package.id);
    return _account.goesBack
        ? givePackageMoneyBack(api, id, money)
        : receivePackageMoney(api, id, money: money, paidBefore: _account.paid);
  }

  @override
  Widget build(BuildContext context) => staysWhileSaving(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_news case final MoneySaved saved) _SavedLine(_savedText(saved)),
        if (_account.isSettled) _settled() else if (_news is MoneySaved) _more() else _fields(),
        if (_problem case final problem?) FormProblem(problem, key: const ValueKey('receive-error')),
        if (!_account.isSettled && _news is! MoneySaved) ...[const SizedBox(height: 16), _button()],
      ]));

  String _savedText(MoneySaved saved) {
    final amount = _egp(saved.money.amount);
    final said = saved.wentBack ? _t('اترجّع $amount', '$amount given back') : _t('اتسجّل $amount', '$amount saved');
    if (_account.isSettled) return said;
    return _t('$said، الباقي ${_egp(_account.open)}', '$said, ${_egp(_account.open)} left');
  }

  String? get _problem => switch (_news) {
        MoneyNotSaved(:final why) => why,
        MoneyTooLate() => _account.isSettled
            ? _t('$_tooLate مفيش باقي على الباقة.', '$_tooLate Nothing is left to pay.')
            : _t('$_tooLate الباقي دلوقتي ${_egp(_account.open)}.', '$_tooLate ${_egp(_account.open)} is left now.'),
        _ => null,
      };

  String get _tooLate => _t(
        'حد تاني سجّل فلوس على الباقة دي دلوقتي، فالمبلغ اللي كتبته ما اتسجّلش.',
        'Somebody else wrote money down for this package just now, so yours was not saved.',
      );

  Widget _settled() => Align(
        alignment: AlignmentDirectional.centerStart,
        child: DeskPill(
          _account.package.isCancelled ? balanceText(0, isArabic: _isArabic) : _t('مدفوعة بالكامل', 'Paid in full'),
          color: AppColors.success,
          icon: Icons.check_circle_outline,
        ),
      );

  Widget _more() => Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          key: const ValueKey('more-money'),
          onPressed: () => setState(() => _news = null),
          icon: const Icon(Icons.add, size: 18),
          label: Text(_account.goesBack ? _t('رجّعت مبلغ تاني؟', 'Gave more back?') : _t('استلمت مبلغ تاني؟', 'Received more?')),
        ),
      );

  Widget _fields() => Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AmountField(
            controller: _amount,
            most: _account.open,
            isArabic: _isArabic,
            label: _account.goesBack ? _t('المبلغ اللي رجع للعضو (ج.م)', 'Amount given back (EGP)') : null,
          ),
          const SizedBox(height: 12),
          MethodField(value: _method, isArabic: _isArabic, onChanged: (v) => setState(() => _method = v)),
        ]),
      );

  Widget _button() => AppButton(
        key: const ValueKey('receive-money'),
        text: _account.goesBack ? _t('رجّعت الفلوس', 'I gave the money back') : _t('استلمت الفلوس', 'I received the money'),
        icon: Icons.payments_outlined,
        isLoading: isSaving,
        onPressed: isSaving ? null : _press,
      );
}

/// «اتسجّل 500 ج.م، الباقي 800 ج.م», read out by a screen reader when it appears.
class _SavedLine extends StatelessWidget {
  final String text;

  const _SavedLine(this.text);

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.check_circle, color: AppColors.success),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, key: const ValueKey('money-saved'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      );
}
