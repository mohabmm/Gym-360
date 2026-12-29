import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../data/package_payments.dart';
import '../corrections/correct_price_dialog.dart';
import '../corrections/package_correction_texts.dart';
import 'correct_payment_dialog.dart';
import 'money_fields.dart';
import 'package_account.dart';
import 'receive_money.dart';

/// The money of one package: what is left to pay, "received the money" for all of it or a part, and
/// everything written down before, where a mistake can be put right.
Future<void> showPackageMoney(BuildContext context, SessionPackageModel package) =>
    showSavingSheet<void>(context, (_) => PackageMoneySheet(package: package));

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
            data: (rows) => _Account(PackageAccount(package, rows)),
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
  final PackageAccount account;

  const _Account(this.account);

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final package = account.package;
    final price = package.isCancelled ? ('ثمن الحصص اللي اتاخدت', 'The sessions taken') : ('السعر', 'Price');
    final left = account.goesBack ? ('فاضل للعضو', 'Still to give back') : ('الباقي', 'Still to pay');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Line(price, account.price + account.forgiven),
      if (account.forgiven > 0) _Line(const ('الجيم اتنازل عن', 'The gym let go'), account.forgiven),
      if (package.canBeCorrected && !package.isTrial) _PriceIsWrong(package),
      _Line(('اتدفع', 'Paid'), account.paid),
      _Line(left, account.goesBack ? account.open : account.left, strong: true),
      const SizedBox(height: 16),
      ReceiveMoney(account),
      if (account.payments.isNotEmpty) DeskSectionLabel(isArabic ? 'اللي اتسجل قبل كده' : 'Written down so far'),
      for (final p in account.payments) _PaymentRow(account: account, payment: p),
    ]);
  }
}

/// One sum of the account, its name in both languages first.
class _Line extends StatelessWidget {
  final (String, String) name;
  final double amount;
  final bool strong;

  const _Line(this.name, this.amount, {this.strong = false});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final texts = Theme.of(context).textTheme;
    final style = strong ? texts.titleMedium?.copyWith(fontWeight: FontWeight.w800) : texts.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: [
        Text(isArabic ? name.$1 : name.$2, style: style),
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

/// One payment: how much, how, when and who wrote it. A cancelled one is crossed out with its reason.
class _PaymentRow extends StatelessWidget {
  final PackageAccount account;
  final PackagePayment payment;

  const _PaymentRow({required this.account, required this.payment});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);
    final cancelled = payment.isCancelled;
    final details = [
      methodText(payment.method, isArabic: isArabic),
      if (payment.paidAt case final day?) DateFormatter.formatShort(day),
      if ((payment.recordedBy ?? '').isNotEmpty) asName(payment.recordedBy!),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              givenBackText(payment.amount, isArabic: isArabic),
              style: theme.textTheme.titleSmall?.copyWith(decoration: cancelled ? TextDecoration.lineThrough : null),
            ),
            Text(details, style: theme.textTheme.bodySmall?.copyWith(color: context.mutedText)),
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
            onPressed: () => showCorrectPayment(context, account, payment),
            child: Text(isArabic ? 'تصليح' : 'Correct'),
          ),
      ]),
    );
  }
}
