/// Who can give somebody a new password when they forgot theirs. It goes from above (the server's
/// PasswordReach): reception helps members and coaches, a manager reception, the owner the staff.
enum PasswordHelper {
  reception('الاستقبال', 'reception'),
  managerOrOwner('المدير أو المالك', 'your manager or the owner'),
  owner('المالك', 'the owner'),
  gym360('فريق جيم 360', 'the Gym 360 team');

  const PasswordHelper(this._ar, this._en);

  final String _ar;
  final String _en;

  /// Said to who typed a wrong current password.
  String text({required bool isArabic}) =>
      isArabic ? 'لو ناسيها، اطلب واحدة جديدة من $_ar.' : 'If you forgot it, ask $_en for a new one.';
}
