import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/last_data.dart';
import '../../../../core/reloads.dart';
import '../../../../core/providers.dart';
import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';
import '../providers/membership_providers.dart';
import '../widgets/session_packages_section.dart';

class MembershipScreen extends ConsumerWidget {
  const MembershipScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final authState = ref.watch(authProvider);
    final user = authState.valueOrNull?.user;
    final memberships = user?.gymMemberships ?? [];
    // Membership card and payment history belong to modules that PT gyms keep off.
    final flags = ref.watch(featureFlagsProvider);
    final showMembership = flags.isEnabled(FeatureFlagKeys.gymMemberships);
    final showPayments = flags.isEnabled(FeatureFlagKeys.gymFinance);

    return Scaffold(
      appBar: AppBar(
        title: Text(showMembership
            ? (isArabic ? 'عضويتي' : 'My Membership')
            : (isArabic ? 'باقاتي' : 'My packages')),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () => reloadOrSay(context, [
          ref.refresh(activePackagesProvider.future),
          ref.refresh(allPackagesProvider.future),
          ref.refresh(myPackageInterestProvider.future),
          if (showPayments) ref.refresh(paymentHistoryProvider.future),
        ]),
        child: CustomScrollView(
          // Always pullable: one package does not fill the screen.
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Current gym membership
            if (showMembership && memberships.isNotEmpty)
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
                  isArabic ? 'باقات الحصص' : 'Session packages',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SessionPackagesSection()),

            // Payment history
            if (showPayments)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text(
                    isArabic ? 'سجل المدفوعات' : 'Payment History',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),

            if (showPayments)
              Consumer(
                builder: (context, ref, _) {
                  final paymentsAsync = ref.watch(paymentHistoryProvider);
                  return paymentsAsync.when(
                    skipError: ref.watch(keepLastDataProvider),
                    data: (payments) {
                      if (payments.isEmpty) {
                        return SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            child: Text(
                              isArabic ? 'لا توجد مدفوعات' : 'No payments',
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
                          isArabic ? 'ماقدرناش نحمّل المدفوعات' : "Couldn't load your payments",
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
        membership.isActive ?? (membership.status?.toLowerCase() == 'active');
    final statusText = active
        ? (isArabic ? 'نشط' : 'Active')
        : (membership.status != null && membership.status!.isNotEmpty
            ? membership.status!
            : (isArabic ? 'غير نشط' : 'Inactive'));
    final statusColor = active
        ? Colors.green
        : (membership.status?.toLowerCase() == 'frozen'
            ? Colors.blue
            : Colors.red);

    final subtitle = membership.membershipType ??
        (membership.section != null
            ? (isArabic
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
                    membership.gymName ?? (isArabic ? 'الجيم' : 'Gym'),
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
            if (membership.memberNumber != null &&
                membership.memberNumber!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '${isArabic ? 'رقم العضوية:' : 'Member #'} ${membership.memberNumber}',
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
                    ?.copyWith(color: context.accentText),
              ),
            ],
            if (membership.endDate != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.event_outlined, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    '${isArabic ? 'تنتهي في:' : 'Expires:'} ${DateFormat(isArabic ? 'dd/MM/yyyy' : 'MMM dd, yyyy').format(membership.endDate!)}',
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
                    '${isArabic ? 'المدرب:' : 'Trainer:'} ${membership.assignedTrainerName}',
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
        ? DateFormat(isArabic ? 'dd/MM/yyyy' : 'MMM dd, yyyy')
            .format(payment.paidAt!.toLocal())
        : '-';

    // `me/payments` names it paymentMethod; older answers called it method.
    final method = (payment.paymentMethod ?? payment.method).trim();
    final hasMethod = method.isNotEmpty && method.toLowerCase() != 'none';
    final voided = payment.status.toLowerCase() == 'voided';
    // The desk handed money back: a payment with a minus.
    final givenBack = payment.amount < 0;
    final subtitleText = [
      dateStr,
      if (hasMethod) _methodLabel(method, isArabic),
      // In words, not only in red: a cancelled receipt is not money paid.
      if (voided) isArabic ? 'ملغية' : 'Cancelled',
    ].join(' • ');

    return ListTile(
      leading: Icon(
        Icons.receipt_outlined,
        color: voided ? Colors.red : Colors.green,
      ),
      title: Text(givenBack ? (isArabic ? 'فلوس رجعت لك' : 'Given back to you') : _purposeLabel(payment.purpose, isArabic)),
      subtitle: Text(subtitleText),
      trailing: Text(
        NumberFormatter.formatCurrency(Egp(payment.amount.abs()), language: AppLanguage.of(context)),
        style: TextStyle(
          color: voided ? Colors.red : Colors.green,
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
      return isArabic ? 'اشتراك العضوية' : 'Membership';
    case 'SessionPackage':
      return isArabic ? 'باقة حصص' : 'Session Package';
    case 'DropIn':
    case 'SingleSession':
      return isArabic ? 'حصة مفردة' : 'Single Session';
    case 'Other':
      return isArabic ? 'أخرى' : 'Other';
    default:
      return purpose;
  }
}

String _methodLabel(String method, bool isArabic) {
  switch (method) {
    case 'Cash':
      return isArabic ? 'نقداً' : 'Cash';
    case 'Card':
      return isArabic ? 'بطاقة' : 'Card';
    case 'BankTransfer':
      return isArabic ? 'تحويل بنكي' : 'Bank transfer';
    case 'Wallet':
      return isArabic ? 'محفظة إلكترونية' : 'Wallet';
    default:
      return method;
  }
}
