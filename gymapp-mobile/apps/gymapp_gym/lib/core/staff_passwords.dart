import 'package:gymapp_core/gymapp_core.dart';

/// Somebody at the desk: their account and their job ([AppConstants.roleOwner] and so on).
typedef StaffPerson = ({String? userId, String? role});

/// Whom of the staff [me] may give a new password to: the owner everybody, a manager the
/// receptionists, nobody themselves (that is in the settings). The server decides by the same rule.
bool mayGiveStaffPassword(StaffPerson me, StaffModel colleague) {
  if (colleague.userId == me.userId) return false;
  return switch (me.role) {
    AppConstants.roleOwner => true,
    AppConstants.roleManager => colleague.staffRole.toLowerCase() == AppConstants.roleReceptionist,
    _ => false,
  };
}

/// Who can give a new password to somebody with this job at the gym.
PasswordHelper passwordHelperOf(String? role) => switch (role) {
      AppConstants.roleOwner => PasswordHelper.gym360,
      AppConstants.roleManager => PasswordHelper.owner,
      _ => PasswordHelper.managerOrOwner,
    };
