import 'package:flutter/material.dart';

import '../network/api_exceptions.dart';
import '../network/connection_error_text.dart';
import '../widgets/app_text_field.dart';
import 'password_change.dart';

/// "Change my password", for the settings of any of the apps. [save] sends it to the server
/// (`ApiClient.changePassword`); the form stays open with what was typed until the server takes it.
Future<void> changeMyPassword(BuildContext context, Future<void> Function(PasswordChange) save) async {
  final changed = await showDialog<bool>(
    context: context,
    // A stray tap beside it must not lose what was typed.
    barrierDismissible: false,
    builder: (_) => _ChangePasswordDialog(save: save),
  );
  if (changed != true || !context.mounted) return;
  final done = _t(
    context,
    'كلمة المرور اتغيّرت. أي موبايل تاني كان مفتوح بحسابك هيحتاج يسجّل الدخول بيها.',
    'Your password is changed. Any other phone with your account open has to sign in with it.',
  );
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
}

/// The row's name in the settings of the apps.
String changePasswordTitle({required bool isArabic}) => isArabic ? 'تغيير كلمة المرور' : 'Change password';

bool _isArabic(BuildContext context) => Localizations.localeOf(context).languageCode == 'ar';
String _t(BuildContext context, String ar, String en) => _isArabic(context) ? ar : en;

class _ChangePasswordDialog extends StatefulWidget {
  final Future<void> Function(PasswordChange) save;

  const _ChangePasswordDialog({required this.save});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save(PasswordChange(current: _current.text, next: _next.text));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = _refusal(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _refusal(Object error) =>
      ConnectionErrorText.of(error, isArabic: _isArabic(context)) ??
      switch (error is ApiException ? error.errorCode : null) {
        ApiException.wrongPasswordCode => _t(
            context,
            'كلمة المرور الحالية مش صح. لو ناسيها، اطلب واحدة جديدة من الاستقبال.',
            'The current password is not right. If you forgot it, ask reception for a new one.',
          ),
        'VALIDATION_ERROR' => _t(
            context,
            'كلمة المرور الجديدة ضعيفة. اختار واحدة أطول.',
            'The new password is too weak. Choose a longer one.',
          ),
        _ => _t(context, 'ماقدرناش نغيّر كلمة المرور. جرّب تاني.', 'Could not change the password. Try again.'),
      };

  String? _checkCurrent(String? typed) =>
      (typed ?? '').isEmpty ? _t(context, 'اكتب كلمة المرور الحالية', 'Type your current password') : null;

  String? _checkNext(String? typed) {
    final next = typed ?? '';
    if (next.length < 8) return _t(context, '8 حروف أو أرقام على الأقل', 'At least 8 characters');
    if (next == _current.text) return _t(context, 'اختار كلمة مرور غير الحالية', 'Choose one that is not the current one');
    return null;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(changePasswordTitle(isArabic: _isArabic(context))),
        content: Form(key: _form, child: _fields(context)),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: Text(_t(context, 'إلغاء', 'Cancel'))),
          FilledButton(onPressed: _saving ? null : _save, child: Text(_t(context, 'حفظ', 'Save'))),
        ],
      );

  Widget _fields(BuildContext context) {
    final error = _error;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppPasswordField(
        label: _t(context, 'كلمة المرور الحالية', 'Current password'),
        controller: _current,
        validator: _checkCurrent,
        textInputAction: TextInputAction.next,
      ),
      const SizedBox(height: 12),
      AppPasswordField(
        label: _t(context, 'كلمة المرور الجديدة', 'New password'),
        controller: _next,
        validator: _checkNext,
        textInputAction: TextInputAction.done,
      ),
      if (error != null) ...[
        const SizedBox(height: 12),
        Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ],
    ]);
  }
}
