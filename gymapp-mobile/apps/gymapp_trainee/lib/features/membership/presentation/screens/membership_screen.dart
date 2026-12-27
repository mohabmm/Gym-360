import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/reloads.dart';
import '../../../../core/providers.dart';
import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';
import '../providers/membership_providers.dart';
import '../widgets/session_packages_section.dart';

class MembershipScreen extends ConsumerWidget {
  const MembershipScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(4914) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final authState = ref.watch(authProvider);
    final user = authState.valueOrNull?.user;
    final memberships = user?.gymMemberships ?? [];
    // Membership card and payment history belong to modules that PT gyms keep off.
    final flags = ref.watch(featureFlagsProvider);
    final showMembership = flags.isEnabled(FeatureFlagKeys.gymMemberships);
    final showPayments = flags.isEnabled(FeatureFlagKeys.gymFinance);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4915) ? (!(showMembership)) : (showMembership))
            ? ((mutOn(4916) ? (!(isArabic)) : (isArabic)) ? 'عضويتي' : 'My Membership')
            : ((mutOn(4917) ? (!(isArabic)) : (isArabic)) ? 'باقاتي' : 'My packages')),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () => reloadOrSay(context, [
          ref.refresh(activePackagesProvider.future),
          ref.refresh(allPackagesProvider.future),
          ref.refresh(myPackageInterestProvider.future),
          if ((mutOn(4918) ? (!(showPayments)) : (showPayments))) ref.refresh(paymentHistoryProvider.future),
        ]),
        child: CustomScrollView(
          // Always pullable: one package does not fill the screen.
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Current gym membership
            if ((mutOn(4919) ? (showMembership || memberships.isNotEmpty) : (showMembership && (mutOn(4920) ? (memberships.isEmpty) : (memberships.isNotEmpty)))))
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _MembershipCard(
                    membership: memberships[index],
                    isArabic: isArabic,
                  ),
                  childCount: memberships.length,
                ),
              ),

            // Session packages
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  (mutOn(4921) ? (!(isArabic)) : (isArabic)) ? 'باقات الحصص' : 'Session packages',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SessionPackagesSection()),

            // Payment history
            if ((mutOn(4922) ? (!(showPayments)) : (showPayments)))
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text(
                    (mutOn(4923) ? (!(isArabic)) : (isArabic)) ? 'سجل المدفوعات' : 'Payment History',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),

            if ((mutOn(4924) ? (!(showPayments)) : (showPayments)))
              Consumer(
                builder: (context, ref, _) {
                  final paymentsAsync = ref.watch(paymentHistoryProvider);
                  return paymentsAsync.when(
                    data: (payments) {
                      if ((mutOn(4925) ? (!(payments.isEmpty)) : mutOn(4926) ? (payments.isNotEmpty) : (payments.isEmpty))) {
                        return SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            child: Text(
                              (mutOn(4927) ? (!(isArabic)) : (isArabic)) ? 'لا توجد مدفوعات' : 'No payments',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        );
                      }
                      return SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (ctx, i) => _PaymentTile(
                            payment: payments[i],
                            isArabic: isArabic,
                          ),
                          childCount: payments.length,
                        ),
                      );
                    },
                    loading: () => const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                    // Said in words: an empty list here reads as "you never paid".
                    error: (e, _) => SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Text(
                          (mutOn(4928) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل المدفوعات' : "Couldn't load your payments",
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ),
                  );
                },
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      )),
    );
  }
}

class _MembershipCard extends StatelessWidget {
  final GymMembershipModel membership;
  final bool isArabic;

  const _MembershipCard({required this.membership, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    // /identity/profile returns only isActive flag for membership status;
    // membership.status (string) and membershipType are optional extras. Use
    // isActive as the authoritative "active" signal and hide the badge
    // entirely when we have nothing meaningful to show (fixes BUG-12 where
    // the card rendered with two empty rows).
    final active =
        membership.isActive ?? ((mutOn(4929) ? (membership.status?.toLowerCase() != 'active') : ((mutOn(4930) ? (membership.status?.toUpperCase()) : (membership.status?.toLowerCase())) == 'active')));
    final statusText = (mutOn(4931) ? (!(active)) : (active))
        ? ((mutOn(4932) ? (!(isArabic)) : (isArabic)) ? 'نشط' : 'Active')
        : ((mutOn(4933) ? (membership.status != null || membership.status!.isNotEmpty) : (membership.status != null && (mutOn(4935) ? (membership.status!.isEmpty) : (membership.status!.isNotEmpty))))
            ? membership.status!
            : ((mutOn(4936) ? (!(isArabic)) : (isArabic)) ? 'غير نشط' : 'Inactive'));
    final statusColor = (mutOn(4937) ? (!(active)) : (active))
        ? Colors.green
        : ((mutOn(4938) ? (membership.status?.toLowerCase() != 'frozen') : ((mutOn(4939) ? (membership.status?.toUpperCase()) : (membership.status?.toLowerCase())) == 'frozen'))
            ? Colors.blue
            : Colors.red);

    final subtitle = membership.membershipType ??
        (membership.section != null
            ? ((mutOn(4941) ? (!(isArabic)) : (isArabic))
                ? 'قسم: ${membership.section}'
                : 'Section: ${membership.section}')
            : null);

    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    membership.gymName ?? ((mutOn(4942) ? (!(isArabic)) : (isArabic)) ? 'الصالة' : 'Gym'),
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 12),
                  ),
                ),
              ],
            ),
            if ((mutOn(4943) ? (membership.memberNumber != null ||
                membership.memberNumber!.isNotEmpty) : (membership.memberNumber != null &&
                (mutOn(4945) ? (membership.memberNumber!.isEmpty) : (membership.memberNumber!.isNotEmpty))))) ...[
              const SizedBox(height: 4),
              Text(
                '${(mutOn(4946) ? (!(isArabic)) : (isArabic)) ? 'رقم العضوية:' : 'Member #'} ${membership.memberNumber}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.primary),
              ),
            ],
            if (membership.endDate != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.event_outlined, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    '${(mutOn(4949) ? (!(isArabic)) : (isArabic)) ? 'تنتهي في:' : 'Expires:'} ${DateFormat((mutOn(4950) ? (!(isArabic)) : (isArabic)) ? 'dd/MM/yyyy' : 'MMM dd, yyyy').format(membership.endDate!)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ],
            if (membership.assignedTrainerName != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    '${(mutOn(4952) ? (!(isArabic)) : (isArabic)) ? 'المدرب:' : 'Trainer:'} ${membership.assignedTrainerName}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  final PaymentModel payment;
  final bool isArabic;

  const _PaymentTile({required this.payment, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final dateStr = payment.paidAt != null
        ? DateFormat((mutOn(4954) ? (!(isArabic)) : (isArabic)) ? 'dd/MM/yyyy' : 'MMM dd, yyyy')
            .format(payment.paidAt!.toLocal())
        : '-';

    // `me/payments` names it paymentMethod; older answers called it method.
    final method = (payment.paymentMethod ?? payment.method).trim();
    final hasMethod = (mutOn(4955) ? (method.isNotEmpty || method.toLowerCase() != 'none') : ((mutOn(4956) ? (method.isEmpty) : (method.isNotEmpty)) && (mutOn(4957) ? (method.toLowerCase() == 'none') : ((mutOn(4958) ? (method.toUpperCase()) : (method.toLowerCase())) != 'none'))));
    final voided = (mutOn(4959) ? (payment.status.toLowerCase() != 'voided') : ((mutOn(4960) ? (payment.status.toUpperCase()) : (payment.status.toLowerCase())) == 'voided'));
    final subtitleText = [
      dateStr,
      if ((mutOn(4961) ? (!(hasMethod)) : (hasMethod))) _methodLabel(method, isArabic),
      // In words, not only in red: a cancelled receipt is not money paid.
      if ((mutOn(4962) ? (!(voided)) : (voided))) (mutOn(4963) ? (!(isArabic)) : (isArabic)) ? 'ملغية' : 'Cancelled',
    ].join(' • ');

    return ListTile(
      leading: Icon(
        Icons.receipt_outlined,
        color: (mutOn(4964) ? (!(voided)) : (voided)) ? Colors.red : Colors.green,
      ),
      title: Text(_purposeLabel(payment.purpose, isArabic)),
      subtitle: Text(subtitleText),
      trailing: Text(
        NumberFormatter.formatCurrency(Egp(payment.amount), language: AppLanguage.of(context)),
        style: TextStyle(
          color: (mutOn(4965) ? (!(voided)) : (voided)) ? Colors.red : Colors.green,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Turns the backend's bare enum name for a payment purpose
/// (Membership, SessionPackage, DropIn, Other) into a user-friendly label.
String _purposeLabel(String purpose, bool isArabic) {
  switch (purpose) {
    case 'Membership':
      return (mutOn(4966) ? (!(isArabic)) : (isArabic)) ? 'اشتراك العضوية' : 'Membership';
    case 'SessionPackage':
      return (mutOn(4967) ? (!(isArabic)) : (isArabic)) ? 'باقة حصص' : 'Session Package';
    case 'DropIn':
    case 'SingleSession':
      return (mutOn(4968) ? (!(isArabic)) : (isArabic)) ? 'حصة مفردة' : 'Single Session';
    case 'Other':
      return (mutOn(4969) ? (!(isArabic)) : (isArabic)) ? 'أخرى' : 'Other';
    default:
      return purpose;
  }
}

String _methodLabel(String method, bool isArabic) {
  switch (method) {
    case 'Cash':
      return (mutOn(4970) ? (!(isArabic)) : (isArabic)) ? 'نقداً' : 'Cash';
    case 'Card':
      return (mutOn(4971) ? (!(isArabic)) : (isArabic)) ? 'بطاقة' : 'Card';
    case 'BankTransfer':
      return (mutOn(4972) ? (!(isArabic)) : (isArabic)) ? 'تحويل بنكي' : 'Bank transfer';
    case 'Wallet':
      return (mutOn(4973) ? (!(isArabic)) : (isArabic)) ? 'محفظة إلكترونية' : 'Wallet';
    default:
      return method;
  }
}
