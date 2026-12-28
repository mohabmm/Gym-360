import 'package:flutter/material.dart';

import 'password_change.dart';
import 'password_form.dart';
import 'password_helper.dart';

/// "Change my password", for the settings of any of the apps. [save] sends it to the server
/// (`ApiClient.changePassword`); the form stays open with what was typed until the server takes it.
/// [helper] is whom to ask when they forgot the current one.
Future<void> changeMyPassword(BuildContext context, Future<void> Function(PasswordChange) save,
    {PasswordHelper helper = PasswordHelper.reception}) async {
  final changed = await showDialog<bool>(
    context: context,
    // A stray tap beside it must not lose what was typed.
    barrierDismissible: false,
    builder: (_) => _ChangePasswordDialog(save: save, helper: helper),
  );
  if (changed != true || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(passwordChangedNotice(isArabic: _isArabic(context)));
}

/// Said once the server took a new password.
SnackBar passwordChangedNotice({required bool isArabic}) => SnackBar(
      content: Text(isArabic
          ? 'كلمة المرور اتغيّرت. أي موبايل تاني كان مفتوح بحسابك هيحتاج يسجّل الدخول بيها.'
          : 'Your password is changed. Any other phone with your account open has to sign in with it.'),
    );

/// The row's name in the settings of the apps.
String changePasswordTitle({required bool isArabic}) => isArabic ? 'تغيير كلمة المرور' : 'Change password';

bool _isArabic(BuildContext context) => Localizations.localeOf(context).languageCode == 'ar';
String _t(BuildContext context, String ar, String en) => _isArabic(context) ? ar : en;

class _ChangePasswordDialog extends StatefulWidget {
  final Future<void> Function(PasswordChange) save;
  final PasswordHelper helper;

  const _ChangePasswordDialog({required this.save, required this.helper});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  late final _form = PasswordForm(helper: widget.helper);

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final isSaved = await _form.send(widget.save);
    if (isSaved && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _form,
        builder: (context, _) => AlertDialog(
          scrollable: true,
          title: Text(changePasswordTitle(isArabic: _isArabic(context))),
          content: PasswordFormFields(form: _form),
          actions: [
            TextButton(
              onPressed: _form.isSaving ? null : () => Navigator.pop(context),
              child: Text(_t(context, 'إلغاء', 'Cancel')),
            ),
            FilledButton(onPressed: _form.isSaving ? null : _save, child: Text(_t(context, 'حفظ', 'Save'))),
          ],
        ),
      );
}
