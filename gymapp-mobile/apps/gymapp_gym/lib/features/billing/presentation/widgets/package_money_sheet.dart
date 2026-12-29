import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_refresh.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../data/package_corrections.dart';
import '../../data/package_payments.dart';
import '../corrections/correct_price_dialog.dart';
import '../corrections/package_correction_texts.dart';
import '../package_numbers.dart';
import 'correct_payment_dialog.dart';
import 'money_fields.dart';

/// The money of one package: what is left to pay, "received the money" for all of it or a part, and
/// everything written down before, where a mistake can be put right.
Future<void> showPackageMoney(BuildContext context, SessionPackageModel package) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => PackageMoneySheet(package: package),
    );

class PackageMoneySheet extends ConsumerWidget {
  final SessionPackageModel package;

  const PackageMoneySheet({super.key, required this.package});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final payments = ref.watch(packagePaymentsProvider(package.id));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          _title(context, isArabic),
          const SizedBox(height: 12),
          payments.when(
            skipLoadingOnReload: true,
            data: (rows) => _Account(package: package, payments: rows, isArabic: isArabic),
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
            error: (_, __) => DeskLoadFailed(
              isArabic ? 'تعذر تحميل المدفوعات' : 'Could not load the payments',
              onRetry: () => ref.invalidate(packagePaymentsProvider(package.id)),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _title(BuildContext context, bool isArabic) {
    final member = (package.memberName ?? '').trim();
    final name = packageDisplayName(package.packageName ?? package.name, isArabic);
    return Text(
      member.isEmpty ? name : '${asName(member)} · $name',
      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    );
  }
}

class _Account extends StatelessWidget {
  final SessionPackageModel package;
  final List<PackagePayment> payments;
  final bool isArabic;

  const _Account({required this.package, required this.payments, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final price = package.amountDue ?? package.totalPrice?.amount ?? 0;
    final paid = paidOf(payments);
    final left = price - paid;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _line(context, _priceLabel, price),
      if (package.canBeCorrected && !package.isTrial) _PriceIsWrong(package),
      _line(context, isArabic ? 'اتدفع' : 'Paid', paid),
      if (package.isCancelled && left < 0)
        _line(context, isArabic ? 'فاضل للعضو' : 'Still to give back', -left, strong: true)
      else
        _line(context, isArabic ? 'الباقي' : 'Still to pay', left, strong: true),
      const SizedBox(height: 16),
      if (left > 0)
        _MoneyForm(package: package, paid: paid, left: left)
      else if (package.isCancelled && left < 0)
        _MoneyForm(package: package, paid: paid, left: -left, goesBack: true)
      else
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: DeskPill(_settled, color: AppColors.success, icon: Icons.check_circle_outline),
        ),
      if (payments.isNotEmpty) DeskSectionLabel(isArabic ? 'اللي اتسجل قبل كده' : 'Written down so far'),
      for (final p in payments) _PaymentRow(package: package, payment: p, paid: paid, left: left, isArabic: isArabic),
    ]);
  }

  String get _priceLabel => package.isCancelled
      ? (isArabic ? 'ثمن الحصص اللي اتاخدت' : 'The sessions taken')
      : (isArabic ? 'السعر' : 'Price');

  String get _settled => package.isCancelled ? balanceText(0, isArabic: isArabic) : (isArabic ? 'مدفوعة بالكامل' : 'Paid in full');

  Widget _line(BuildContext context, String label, double amount, {bool strong = false}) {
    final style = strong
        ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: [
        Text(label, style: style),
        Text(moneyText(amount, isArabic: isArabic), style: style),
      ]),
    );
  }
}

/// Beside the price, for who may put a wrong sale right.
class _PriceIsWrong extends ConsumerWidget {
  final SessionPackageModel package;

  const _PriceIsWrong(this.package);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(mayCorrectProvider)) return const SizedBox.shrink();
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        key: const ValueKey('price-is-wrong'),
        style: TextButton.styleFrom(padding: EdgeInsets.zero),
        // The price shown here is the old one once it is corrected, so this sheet closes first.
        onPressed: () {
          final page = Navigator.of(context);
          page.pop();
          showCorrectPrice(page.context, package);
        },
        child: Text(isArabic ? 'السعر غلط؟ صلّحه' : 'Wrong price? Correct it'),
      ),
    );
  }
}

/// "I received the money", or "I gave it back" for a cancelled package: the whole of what is left is
/// filled in; a part is typed over it.
class _MoneyForm extends ConsumerStatefulWidget {
  final SessionPackageModel package;
  final double paid;
  final double left;
  final bool goesBack;

  const _MoneyForm({required this.package, required this.paid, required this.left, this.goesBack = false});

  @override
  ConsumerState<_MoneyForm> createState() => _MoneyFormState();
}

class _MoneyFormState extends ConsumerState<_MoneyForm> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: plainAmount(widget.left));
  String _method = 'Cash';
  MoneyTyped? _sent;
  bool _busy = false;
  bool _changedSince = false;
  String? _error;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  /// The money was written down (by this try, an earlier one or a colleague): the box asks for what
  /// is left now. Only "someone wrote money down since" is still worth reading.
  @override
  void didUpdateWidget(_MoneyForm old) {
    super.didUpdateWidget(old);
    if (old.paid == widget.paid) return;
    _amount.text = plainAmount(widget.left);
    _sent = null;
    if (!_changedSince) _error = null;
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _receive() async {
    if (_busy || !_form.currentState!.validate()) return;
    final money = _sent = MoneyTyped.keep(_sent, PackageNumbers.price(_amount.text)!, _method);
    final desk = ProviderScope.containerOf(context, listen: false);
    final isArabic = _isArabic;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _send(money);
    } catch (e) {
      _changedSince = e is ApiException && e.statusCode == 409;
      if (mounted) setState(() => _error = staffErrorText(e, isArabic: isArabic));
    } finally {
      // Also after a failure: the money may have been written down although its answer was lost.
      refreshPackageMoney(desk, widget.package);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send(MoneyTyped money) {
    final (api, id) = (ref.read(apiClientProvider), widget.package.id);
    return widget.goesBack
        ? givePackageMoneyBack(api, id, money)
        : receivePackageMoney(api, id, money: money, paidBefore: widget.paid);
  }

  String? get _backLabel => widget.goesBack ? (_isArabic ? 'المبلغ اللي رجع للعضو (ج.م)' : 'Amount given back (EGP)') : null;

  String get _done => widget.goesBack
      ? (_isArabic ? 'رجّعت الفلوس' : 'I gave the money back')
      : (_isArabic ? 'استلمت الفلوس' : 'I received the money');

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AmountField(controller: _amount, most: widget.left, isArabic: _isArabic, label: _backLabel),
          const SizedBox(height: 12),
          MethodField(value: _method, isArabic: _isArabic, onChanged: (v) => setState(() => _method = v)),
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            Text(error, key: const ValueKey('receive-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 16),
          AppButton(
            key: const ValueKey('receive-money'),
            text: _done,
            icon: Icons.payments_outlined,
            isLoading: _busy,
            onPressed: _busy ? null : _receive,
          ),
        ]),
      );
}

/// One payment: how much, how, when and who wrote it. A cancelled one is crossed out with its reason.
class _PaymentRow extends StatelessWidget {
  final SessionPackageModel package;
  final PackagePayment payment;
  final double paid;
  final double left;
  final bool isArabic;

  const _PaymentRow({required this.package, required this.payment, required this.paid, required this.left, required this.isArabic});

  String get _details => [
        methodText(payment.method, isArabic: isArabic),
        if (payment.paidAt case final day?) DateFormatter.formatShort(day),
        if ((payment.recordedBy ?? '').isNotEmpty) asName(payment.recordedBy!),
      ].join(' · ');

  /// The largest sum this line could have been: with what is left to pay or, for money that went
  /// back, with what the gym still keeps.
  double get _most => payment.amount < 0 ? paid - payment.amount : (left > 0 ? left : 0) + payment.amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cancelled = payment.isCancelled;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              givenBackText(payment.amount, isArabic: isArabic),
              style: theme.textTheme.titleSmall?.copyWith(decoration: cancelled ? TextDecoration.lineThrough : null),
            ),
            Text(_details, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500)),
            if (cancelled)
              Text(
                isArabic ? 'اتلغت: ${payment.cancelReason ?? ''}' : 'Cancelled: ${payment.cancelReason ?? ''}',
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.warning),
              ),
          ]),
        ),
        if (!cancelled)
          TextButton(
            key: ValueKey('correct-${payment.id}'),
            onPressed: () => showCorrectPayment(context, package, payment, most: _most),
            child: Text(isArabic ? 'تصليح' : 'Correct'),
          ),
      ]),
    );
  }
}
