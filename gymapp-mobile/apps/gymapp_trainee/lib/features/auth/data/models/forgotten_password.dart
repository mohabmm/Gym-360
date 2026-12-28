/// A new password in place of a forgotten one, with the 6-digit code that was mailed to [email].
/// (The shared `ResetPasswordRequest` names the code `otp`, which the server does not read.)
class ForgottenPasswordChange {
  final String email;
  final String code;
  final String newPassword;

  const ForgottenPasswordChange({required this.email, required this.code, required this.newPassword});

  Map<String, dynamic> toJson() => {'email': email, 'code': code, 'newPassword': newPassword};
}
