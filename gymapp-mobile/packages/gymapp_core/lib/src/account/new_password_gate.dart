import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_model.dart';
import '../widgets/app_button.dart';
import 'change_password_dialog.dart';
import 'new_password_skips.dart';
import 'password_change.dart';
import 'password_form.dart';
import 'password_helper.dart';
import 'typed_password.dart';

/// Stands in front of the whole app (above its router, so no link, notice or back button goes
/// round it): somebody signed in on a password others know chooses their own first. They may skip
/// it, once per phone, only while the server says so.
class NewPasswordGate extends ConsumerWidget {
  /// Who is signed in; null when nobody is.
  final UserModel? person;

  /// Sends the new password, and marks the signed-in person as having one of their own.
  final Future<void> Function(PasswordChange) save;
  final Future<void> Function() signOut;

  /// Whom to ask when what they signed in with no longer works.
  final PasswordHelper helper;
  final Widget child;

  const NewPasswordGate({
    super.key,
    required this.person,
    required this.save,
    required this.signOut,
    this.helper = PasswordHelper.reception,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = this.person;
    if (person == null) return child;
    final isSkipped = person.canSkipNewPassword && ref.watch(newPasswordSkipsProvider).contains(person.id);
    if (!person.onFirstPassword || isSkipped) {
      _forgetTyped(ref);
      return child;
    }

    // Above the app's own navigator there is none for the fields to open their menus in.
    return Navigator(
      key: ValueKey('new-password-${person.id}'),
      onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => _NewPasswordScreen(gate: this, person: person)),
    );
  }
}

/// They are in without this screen: nothing needs what they typed at sign-in. After the build, which
/// must not change a provider.
void _forgetTyped(WidgetRef ref) {
  final typed = ref.read(typedPasswordProvider.notifier);
  if (ref.read(typedPasswordProvider) != null) Future.microtask(() => typed.state = null);
}

class _NewPasswordScreen extends ConsumerStatefulWidget {
  final NewPasswordGate gate;
  final UserModel person;

  const _NewPasswordScreen({required this.gate, required this.person});

  @override
  ConsumerState<_NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends ConsumerState<_NewPasswordScreen> {
  late final _typed = ref.read(typedPasswordProvider.notifier);
  late final _form = PasswordForm(typesItTwice: true, helper: widget.gate.helper, knownCurrent: ref.read(typedPasswordProvider)?.text);

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    // Kept from here: once saved, the app takes this screen's place.
    final messenger = ScaffoldMessenger.of(context);
    final notice = passwordChangedNotice(isArabic: _isArabic);
    final isSaved = await _form.send(widget.gate.save);
    if (!isSaved) return;
    _typed.state = null;
    if (messenger.mounted) messenger.showSnackBar(notice);
  }

  void _skip() {
    _typed.state = null;
    ref.read(newPasswordSkipsProvider.notifier).add(widget.person.id);
  }

  Future<void> _signOut() {
    _typed.state = null;
    return widget.gate.signOut();
  }

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';
  String _t(String ar, String en) => _isArabic ? ar : en;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: ListenableBuilder(listenable: _form, builder: (context, _) => _content(context)),
              ),
            ),
          ),
        ),
      );

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Icon(Icons.lock_reset_rounded, size: 56, color: theme.colorScheme.primary),
      const SizedBox(height: 16),
      Text(
        _t('اختار كلمة مرور جديدة', 'Choose a new password'),
        textAlign: TextAlign.center,
        style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      Text(
        _t('كلمة المرور اللي دخلت بيها فيه غيرك عارفها. اختار واحدة انت بس اللي عارفها.',
            'Other people know the password you signed in with. Choose one only you know.'),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyLarge,
      ),
      const SizedBox(height: 24),
      PasswordFormFields(form: _form),
      const SizedBox(height: 24),
      AppButton(text: _t('حفظ', 'Save'), isLoading: _form.isSaving, onPressed: _form.isSaving ? null : _save),
      const SizedBox(height: 8),
      ..._otherWays(theme),
    ]);
  }

  List<Widget> _otherWays(ThemeData theme) => [
        // Not while it may be changed already: they would leave with the old one in mind.
        if (widget.person.canSkipNewPassword && !_form.mayBeChanged) ...[
          TextButton(onPressed: _form.isSaving ? null : _skip, child: Text(_t('تخطي', 'Skip'))),
          Text(
            _t('تقدر تغيّرها بعدين من الإعدادات.', 'You can change it later in settings.'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
        ],
        TextButton(onPressed: _form.isSaving ? null : _signOut, child: Text(_t('تسجيل الخروج', 'Sign out'))),
      ];
}
