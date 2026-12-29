import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/router.dart';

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

/// Tells the desk that this account was deleted, and how the member comes back: with a new one.
class DeletedAccountCard extends StatelessWidget {
  final UserModel member;
  final bool canAdd;

  const DeletedAccountCard({super.key, required this.member, required this.canAdd});

  @override
  Widget build(BuildContext context) {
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
