import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/contact_buttons.dart';
import '../../../../core/router.dart';
import '../../../billing/presentation/package_money.dart';
import 'current_coach.dart';

/// The status the API sends for an account its owner deleted.
const deletedAccountStatus = 'deleted';

extension DeletedAccount on UserModel {
  bool get hasDeletedAccount => status?.toLowerCase() == deletedAccountStatus;

  /// Their phone and email went on to a new account, or none was made yet.
  bool get _isReplaced => email.startsWith('deleted-');
}

/// What a new member's form starts with.
class NewMemberStart {
  final String firstName;
  final String lastName;
  final String phone;
  final String email;

  const NewMemberStart({required this.firstName, required this.lastName, required this.phone, required this.email});

  /// The same person again. An address the gym's list made up is left for the desk to fill.
  factory NewMemberStart.again(UserModel member) => NewMemberStart(
        firstName: member.firstName,
        lastName: member.lastName,
        phone: member.phone ?? '',
        email: member.email.endsWith('@gymapp.local') ? '' : member.email,
      );
}

/// Sessions or money of theirs are still with the gym: somebody has to call them.
final _stillOpenProvider = FutureProvider.autoDispose.family<({int sessions, bool any}), String>((ref, memberId) async {
  final packages = await ref.watch(memberAllPackagesProvider(memberId).future);
  final now = DateTime.now();
  final running = packages.where((p) => isRunningPackage(p, now));
  return (
    sessions: running.fold(0, (sum, p) => sum + p.remainingSessions),
    any: running.isNotEmpty || packages.any((p) => p.isOpen),
  );
});

/// Tells the desk that this account was deleted, what is still open on it and how to reach its owner,
/// and how the member comes back: with a new one.
class DeletedAccountCard extends ConsumerWidget {
  final UserModel member;
  final bool canAdd;

  const DeletedAccountCard({super.key, required this.member, required this.canAdd});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(_stillOpenProvider(member.id)).valueOrNull ?? (sessions: 0, any: false);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isArabic ? 'الحساب ده اتمسح' : 'This account was deleted',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(_explained(isArabic)),
          if (open.sessions > 0) ...[const SizedBox(height: 8), _WhatIsLeft(open.sessions)],
          if (open.any) ...[
            if (member.phone case final phone?) PhoneText(phone),
            ContactButtons(member.phone),
          ],
          if (canAdd && !member._isReplaced) ...[
            const SizedBox(height: 12),
            AppButton(
              key: const Key('member_new_account'),
              text: isArabic ? 'اعمل حساب جديد' : 'Make a new account',
              icon: Icons.person_add_alt_1,
              onPressed: () => context.push(RoutePaths.addMember, extra: NewMemberStart.again(member)),
            ),
          ],
        ],
      ),
    );
  }

  String _explained(bool isArabic) {
    if (member._isReplaced) {
      return isArabic
          ? 'اتعمل حساب جديد بنفس الموبايل. اللي فات محفوظ هنا.'
          : 'A new account was made with the same phone. What came before is kept here.';
    }
    return isArabic
        ? 'صاحب الحساب مسحه من التطبيق، ومابيفتحش تاني. للرجوع للجيم اعمل حساب جديد بنفس الموبايل والإيميل.'
        : 'It was deleted from the app and does not open again. To come back, make a new account with the same phone and email.';
  }
}

class _WhatIsLeft extends StatelessWidget {
  final int sessions;

  const _WhatIsLeft(this.sessions);

  @override
  Widget build(BuildContext context) => Text(
        Localizations.localeOf(context).languageCode == 'ar'
            ? 'لسه باقي ${sessionsAr(sessions)} على الحساب ده. اتصل بصاحب الحساب واتفقوا، وبعدين الغي الباقي من الباقة تحت ورجّع الفلوس.'
            : 'Sessions still left on it: $sessions. Call its owner and agree, then cancel the rest of the package below and give the money back.',
        style: const TextStyle(fontWeight: FontWeight.w700),
      );
}
