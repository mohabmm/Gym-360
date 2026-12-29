import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'error_text.dart';
import 'first_login.dart';
import 'permissions.dart';
import 'providers.dart';

/// "New password" for a member, a coach or a colleague: the way out when they lost theirs, and how
/// members brought in from an old list get their first one. Only for who may add them.
class GiveFirstPasswordButton extends ConsumerStatefulWidget {
  final UserModel person;
  final LoginApp app;

  /// Reads the person again after it: an email may have been added.
  final void Function(ProviderContainer desk) refresh;

  /// Only the key, for a line in a list.
  final bool isIcon;

  const GiveFirstPasswordButton({super.key, required this.person, required this.app, required this.refresh, this.isIcon = false});

  @override
  ConsumerState<GiveFirstPasswordButton> createState() => _GiveFirstPasswordButtonState();
}

class _GiveFirstPasswordButtonState extends ConsumerState<GiveFirstPasswordButton> {
  bool _busy = false;

  Future<void> _give(bool isArabic) async {
    final agreed = await showDialog<_Agreed>(
      context: context,
      builder: (_) => _ConfirmDialog(name: _name, needsEmail: _hasNoEmail(widget.person.email), isArabic: isArabic),
    );
    if (agreed == null || !mounted) return;

    // Kept from the open page: the old password is gone by the time the answer comes, so the new
    // one is shown even if the desk has left the page.
    final navigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    final desk = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    FirstLogin? login;
    try {
      login = await _send(desk, agreed);
      widget.refresh(desk);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e, isArabic: isArabic))));
    }
    if (mounted) setState(() => _busy = false);
    if (login != null && navigator.mounted) await showFirstLoginDialog(navigator.context, login);
  }

  String get _name => '${widget.person.firstName} ${widget.person.lastName}'.trim();

  Future<FirstLogin> _send(ProviderContainer desk, _Agreed agreed) async {
    final given = await desk.read(apiClientProvider).post<Map<String, dynamic>>(
          ApiEndpoints.identityFirstPassword(UserId(widget.person.id)),
          data: {if (agreed.email != null) 'email': agreed.email},
          parser: (data) => data as Map<String, dynamic>,
        );
    return FirstLogin(
      name: _name,
      email: given['email'] as String,
      phone: widget.person.phone ?? '',
      initialPassword: given['initialPassword'] as String,
      reason: LoginReason.newPassword,
      app: widget.app,
    );
  }

  @override
  Widget build(BuildContext context) {
    final mayAdd = switch (widget.app) {
      LoginApp.member => StaffPermission.addMember,
      LoginApp.coach => StaffPermission.addTrainer,
      LoginApp.staff => StaffPermission.addStaff,
    };
    if (!(ref.watch(authProvider).valueOrNull?.hasPermission(mayAdd) ?? false)) return const SizedBox.shrink();

    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final label = isArabic ? 'كلمة مرور جديدة' : 'New password';
    final onPressed = _busy ? null : () => _give(isArabic);
    return widget.isIcon ? _icon(label, onPressed) : _button(label, onPressed);
  }

  static const _key = ValueKey('give-first-password');

  Widget _icon(String label, VoidCallback? onPressed) =>
      IconButton(key: _key, icon: const Icon(Icons.key_outlined), tooltip: label, onPressed: onPressed);

  Widget _button(String label, VoidCallback? onPressed) => SizedBox(
        width: double.infinity,
        child: AppButton.outlined(key: _key, text: label, icon: Icons.key_outlined, isLoading: _busy, onPressed: onPressed),
      );
}

/// The API's own stand-in address for somebody who came with no email: nobody can sign in with it.
bool _hasNoEmail(String email) => email.isEmpty || email.endsWith('gymapp.local');

/// The desk's yes, with the person's email when they had none.
typedef _Agreed = ({String? email});

class _ConfirmDialog extends StatefulWidget {
  final String name;
  final bool needsEmail;
  final bool isArabic;

  const _ConfirmDialog({required this.name, required this.needsEmail, required this.isArabic});

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  String? _checkEmail(String? typed) {
    if (RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(typed?.trim() ?? '')) return null;
    return widget.isArabic ? 'اكتب إيميل صحيح، هيدخل بيه' : 'Enter a valid email: they sign in with it';
  }

  void _agree() {
    if (!_form.currentState!.validateInView()) return;
    Navigator.of(context).pop<_Agreed>((email: widget.needsEmail ? _email.text.trim() : null));
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    return AlertDialog(
      // The keyboard covers half of a small phone.
      scrollable: true,
      title: Text(isArabic ? 'كلمة مرور جديدة لـ ${widget.name}؟' : 'A new password for ${widget.name}?'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(isArabic
                ? 'لو مش عارف يدخل التطبيق. كلمة المرور القديمة هتقف، ولو داخل من موبايل هيخرج منه. الجديدة بتتعمل له هو بس، والتطبيق هيطلب منه يختار واحدة من عنده.'
                : 'For someone who cannot sign in. Their old password stops working and their phone is signed out. The new one is made for them alone, and the app asks them to choose their own.'),
            if (widget.needsEmail) ...[
              const SizedBox(height: 16),
              AppTextField(
                key: const ValueKey('give-first-password-email'),
                controller: _email,
                label: isArabic ? 'البريد الإلكتروني (للدخول)' : 'Email (used to sign in)',
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                validator: _checkEmail,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(isArabic ? 'إلغاء' : 'Cancel')),
        FilledButton(
          key: const ValueKey('give-first-password-confirm'),
          onPressed: _agree,
          child: Text(isArabic ? 'اعمل كلمة مرور' : 'Make a password'),
        ),
      ],
    );
  }
}
