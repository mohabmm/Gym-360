import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_refresh.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../data/package_payments.dart';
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
    final price = package.totalPrice?.amount ?? 0;
    final paid = paidOf(payments);
    final left = price - paid;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _line(context, isArabic ? 'السعر' : 'Price', price),
      _line(context, isArabic ? 'اتدفع' : 'Paid', paid),
      _line(context, isArabic ? 'الباقي' : 'Still to pay', left, strong: true),
      const SizedBox(height: 16),
      if (left > 0)
        _ReceiveForm(package: package, paid: paid, left: left)
      else
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: DeskPill(isArabic ? 'مدفوعة بالكامل' : 'Paid in full', color: AppColors.success, icon: Icons.check_circle_outline),
        ),
      if (payments.isNotEmpty) DeskSectionLabel(isArabic ? 'اللي اتسجل قبل كده' : 'Written down so far'),
      for (final p in payments) _PaymentRow(package: package, payment: p, left: left, isArabic: isArabic),
    ]);
  }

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

/// "I received the money": the whole of what is left is filled in; a part is typed over it.
class _ReceiveForm extends ConsumerStatefulWidget {
  final SessionPackageModel package;
  final double paid;
  final double left;

  const _ReceiveForm({required this.package, required this.paid, required this.left});

  @override
  ConsumerState<_ReceiveForm> createState() => _ReceiveFormState();
}

class _ReceiveFormState extends ConsumerState<_ReceiveForm> {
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
  void didUpdateWidget(_ReceiveForm old) {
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
      await receivePackageMoney(ref.read(apiClientProvider), widget.package.id, money: money, paidBefore: widget.paid);
    } catch (e) {
      _changedSince = e is ApiException && e.statusCode == 409;
      if (mounted) setState(() => _error = staffErrorText(e, isArabic: isArabic));
    } finally {
      // Also after a failure: the money may have been written down although its answer was lost.
      refreshPackageMoney(desk, widget.package);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AmountField(controller: _amount, most: widget.left, isArabic: _isArabic),
          const SizedBox(height: 12),
          MethodField(value: _method, isArabic: _isArabic, onChanged: (v) => setState(() => _method = v)),
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            Text(error, key: const ValueKey('receive-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 16),
          AppButton(
            key: const ValueKey('receive-money'),
            text: _isArabic ? 'استلمت الفلوس' : 'I received the money',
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
  final double left;
  final bool isArabic;

  const _PaymentRow({required this.package, required this.payment, required this.left, required this.isArabic});

  String get _details => [
        methodText(payment.method, isArabic: isArabic),
        if (payment.paidAt case final day?) DateFormatter.formatShort(day),
        if ((payment.recordedBy ?? '').isNotEmpty) asName(payment.recordedBy!),
      ].join(' · ');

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
              moneyText(payment.amount, isArabic: isArabic),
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
            onPressed: () => showCorrectPayment(context, package, payment, most: left + payment.amount),
            child: Text(isArabic ? 'تصليح' : 'Correct'),
          ),
      ]),
    );
  }
}
