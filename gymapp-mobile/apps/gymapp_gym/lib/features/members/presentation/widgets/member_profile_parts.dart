import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/contact_buttons.dart';
import '../../../../core/desk_ui.dart';
import '../providers/members_provider.dart';
import '../screens/member_list_screen.dart' show memberStatusLabel;
import 'deleted_account.dart';

/// Who the member is and how to reach them.
class MemberHeaderCard extends StatelessWidget {
  final UserModel member;

  const MemberHeaderCard(this.member, {super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final text = Theme.of(context).textTheme;
    final name = '${member.firstName} ${member.lastName}';
    return AppCard(
      child: Row(children: [
        AvatarWidget(imageUrl: member.photoUrl, name: name, size: 64),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              if (member.status?.toLowerCase() == AppConstants.memberFrozen)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Chip(
                    avatar: const Icon(Icons.ac_unit, size: 16),
                    label: Text(isArabic ? 'مجمد' : 'Frozen'),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              if (member.memberNumber != null) PhoneText('#${member.memberNumber}', style: text.bodySmall),
              if (!member.hasDeletedAccount) ..._waysToReach,
              if (member.nationalId?.isNotEmpty ?? false)
                Text('${isArabic ? 'الرقم القومي' : 'National ID'}: ${ltr(member.nationalId!)}', style: text.bodySmall),
            ],
          ),
        ),
      ]),
    );
  }

  List<Widget> get _waysToReach => [
        if (member.phone != null) PhoneText(member.phone!),
        ContactButtons(member.phone),
        if (member.email.isNotEmpty) PhoneText(member.email),
      ];
}

/// The gym membership; nothing for a member who only trains with a coach.
class MembershipCard extends StatelessWidget {
  final UserModel member;

  const MembershipCard(this.member, {super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final membership = member.gymMemberships?.firstOrNull;
    if (membership == null) return const SizedBox.shrink();
    final ends = membership.endDate;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isArabic ? 'تفاصيل الاشتراك' : 'Membership Details',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          _DetailRow(label: isArabic ? 'النوع' : 'Type', value: membership.membershipType ?? '-'),
          _DetailRow(label: isArabic ? 'تاريخ الانتهاء' : 'Expires', value: ends != null ? DateFormatter.formatShort(ends) : '-'),
          _DetailRow(label: isArabic ? 'الحالة' : 'Status', value: _membershipStatus(membership.status, isArabic)),
        ],
      ),
    );
  }
}

/// What the member paid, in a gym that keeps its income here.
class MemberPaymentHistory extends ConsumerWidget {
  final String memberId;

  const MemberPaymentHistory(this.memberId, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(isArabic ? 'سجل المدفوعات' : 'Payment History', style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        ref.watch(memberPaymentsProvider(memberId)).when(
              skipError: true,
              data: (payments) => payments.isEmpty
                  ? Text(isArabic ? 'لا توجد مدفوعات' : 'No payments yet', style: text.bodyMedium)
                  : Column(children: [for (final payment in payments) _line(payment, isArabic)]),
              loading: () => const CircularProgressIndicator(),
              error: (_, __) => Text(isArabic ? 'تعذر التحميل' : 'Failed to load'),
            ),
      ],
    );
  }

  Widget _line(PaymentModel payment, bool isArabic) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.receipt),
        title: Text(givenBackText(payment.amount, isArabic: isArabic)),
        subtitle: payment.day != null ? Text(DateFormatter.formatShort(payment.day!)) : null,
        trailing: Text(_paymentStatusLabel(payment.status, isArabic)),
      );
}

/// The membership's status in the screen's language; a dash when the API sent none.
String _membershipStatus(String? status, bool isArabic) =>
    status == null ? '-' : memberStatusLabel(status, isArabic: isArabic).$1;

String _paymentStatusLabel(String status, bool isArabic) {
  if (!isArabic) return status;
  switch (status.toLowerCase()) {
    case 'completed':
    case 'succeeded':
    case 'paid':
      return 'مكتمل';
    case 'pending':
      return 'قيد الانتظار';
    case 'failed':
      return 'فشل';
    case 'refunded':
      return 'مسترد';
    case 'voided':
    case 'void':
      return 'ملغي';
    default:
      return status;
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(width: 12),
          // A long plan name wraps under itself instead of pushing off the screen.
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
