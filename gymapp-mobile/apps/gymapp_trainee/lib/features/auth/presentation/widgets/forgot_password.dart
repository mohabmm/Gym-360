import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../data/models/forgotten_password.dart';
import '../auth_error_text.dart';
import '../providers/auth_providers.dart';

bool _isArabic(BuildContext context) => Localizations.localeOf(context).languageCode == 'ar';
String _t(BuildContext context, String ar, String en) => _isArabic(context) ? ar : en;

/// A forgotten password, in two steps: the server mails a 6-digit code, then the member types it
/// with the password they want. [email] is what is already written on the sign-in form.
Future<void> resetForgottenPassword(BuildContext context, WidgetRef ref, {required String email}) async {
  final asked = await _askForEmail(context, email);
  if (asked == null || !context.mounted) return;
  final isSent = await _sendCode(context, ref, email: asked);
  if (!isSent || !context.mounted) return;
  final changed = await showDialog<bool>(
    context: context,
    // The member goes to their mail and back: a stray tap must not lose the form.
    barrierDismissible: false,
    builder: (_) => _NewPasswordDialog(email: asked),
  );
  if (changed != true || !context.mounted) return;
  _tell(context, _t(context, 'كلمة المرور اتغيّرت. سجّل دخولك بيها.', 'Your password is changed. Sign in with it.'));
}

/// The address to mail the code to; null when the member backed out or left it empty.
Future<String?> _askForEmail(BuildContext context, String email) async {
  final typed = await showDialog<String>(context: context, builder: (_) => _EmailDialog(email: email));
  return typed == null || typed.isEmpty ? null : typed;
}

/// True once the server has taken the request; a failure is told on the screen.
Future<bool> _sendCode(BuildContext context, WidgetRef ref, {required String email}) async {
  try {
    await ref.read(authRepositoryProvider).forgotPassword(ForgotPasswordRequest(email: email));
    return true;
  } catch (e) {
    if (context.mounted) _tell(context, _notSentText(context, e));
    return false;
  }
}

String _notSentText(BuildContext context, Object error) =>
    ConnectionErrorText.of(error, isArabic: _isArabic(context)) ??
    _t(context, 'تعذر إرسال الطلب، حاول مرة أخرى.', 'Could not send the request. Please try again.');

void _tell(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

class _EmailDialog extends StatefulWidget {
  final String email;

  const _EmailDialog({required this.email});

  @override
  State<_EmailDialog> createState() => _EmailDialogState();
}

class _EmailDialogState extends State<_EmailDialog> {
  late final _email = TextEditingController(text: widget.email);

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(_t(context, 'استعادة كلمة المرور', 'Reset Password')),
        content: TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(labelText: _t(context, 'البريد الإلكتروني', 'Email')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(_t(context, 'إلغاء', 'Cancel'))),
          FilledButton(
            onPressed: () => Navigator.pop(context, _email.text.trim()),
            child: Text(_t(context, 'إرسال', 'Send')),
          ),
        ],
      );
}

/// The code from the mail and the new password. It stays open until the server takes them, and
/// closes with true.
class _NewPasswordDialog extends ConsumerStatefulWidget {
  final String email;

  const _NewPasswordDialog({required this.email});

  @override
  ConsumerState<_NewPasswordDialog> createState() => _NewPasswordDialogState();
}

class _NewPasswordDialogState extends ConsumerState<_NewPasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).resetPassword(
            ForgottenPasswordChange(email: widget.email, code: _typedCode, newPassword: _password.text),
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = authErrorText(e, isArabic: _isArabic(context)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Digits typed on an Arabic keyboard are the same code.
  String get _typedCode => normalizeNumber(_code.text.trim());

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return AlertDialog(
      title: Text(_t(context, 'كلمة مرور جديدة', 'New password')),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(_t(
              context,
              'لو الإيميل ده متسجّل عندنا، هيوصلك عليه كود من 6 أرقام. لو ماوصلش خلال دقايق، كلّم الاستقبال في الجيم.',
              'If this email has an account, a 6-digit code is on its way to it. If it does not come in a few minutes, ask the desk at your gym.',
            )),
            const SizedBox(height: 16),
            AppTextField(
              key: const Key('reset_code'),
              label: _t(context, 'الكود', 'Code'),
              controller: _code,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              validator: (_) => RegExp(r'^\d{6}$').hasMatch(_typedCode) ? null : _t(context, 'الكود 6 أرقام', 'The code is 6 digits'),
            ),
            const SizedBox(height: 12),
            AppPasswordField(
              label: _t(context, 'كلمة المرور الجديدة', 'New password'),
              controller: _password,
              validator: (value) =>
                  (value ?? '').length >= 8 ? null : _t(context, '8 حروف أو أرقام على الأقل', 'At least 8 characters'),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: Text(_t(context, 'إلغاء', 'Cancel'))),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_t(context, 'غيّر كلمة المرور', 'Change password')),
        ),
      ],
    );
  }
}
