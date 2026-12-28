import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../features/pt/presentation/screens/package_interests_screen.dart' show whatsAppUri;

/// The app someone signs in to, with the link sent to them (the web app; it also works as the
/// phone link).
enum LoginApp {
  member('https://mohabmm.github.io/Gym-360/member/', ar: 'تطبيق الأعضاء', en: 'member app'),
  coach('https://mohabmm.github.io/Gym-360/trainer/', ar: 'تطبيق المدرب', en: 'coach app'),
  staff('https://mohabmm.github.io/Gym-360/staff/', ar: 'تطبيق الإدارة', en: 'staff app');

  const LoginApp(this.link, {required this.ar, required this.en});

  final String link;
  final String ar;
  final String en;
}

/// Said on the form before somebody is added.
String firstPasswordHint({required bool isArabic}) => isArabic
    ? 'كلمة المرور اللي هيدخل بيها أول مرة هتظهر لك بعد الإضافة. التطبيق بعدها بيطلب منه يختار واحدة جديدة.'
    : 'Their password for the first sign-in shows after adding them. The app then asks them to choose a new one.';

/// Why the desk is looking at somebody's login details.
enum LoginReason {
  /// A new account was made for them.
  added,

  /// A new account was made for them, but the answer with their first password was lost.
  addedUnanswered,

  /// They already had an account, now linked to this gym: their own password stays.
  linkedExisting,

  /// Their password was lost and the desk gave them a new one.
  newPassword,
}

/// What the desk hands somebody so they can sign in: who they are, their email and password.
class FirstLogin {
  final String name;

  /// The gym's member number; empty or null for a coach, or when the API did not send one.
  final String? memberNumber;

  /// The email they sign in with.
  final String email;
  final String phone;

  /// The password the API answered: one of their own, or the one everybody starts with. The app
  /// never stores or logs it. Null when they keep their own.
  final String? initialPassword;
  final LoginReason reason;
  final LoginApp app;

  const FirstLogin({
    required this.name,
    required this.email,
    required this.phone,
    this.memberNumber,
    this.initialPassword,
    this.reason = LoginReason.added,
    this.app = LoginApp.member,
  });

  bool get _keepsTheirs => reason == LoginReason.linkedExisting;

  bool get _hasPassword => !_keepsTheirs && (initialPassword ?? '').isNotEmpty;

  String title(bool isArabic) {
    if (reason == LoginReason.newPassword) return isArabic ? 'كلمة مرور جديدة' : 'New password';
    return switch (app) {
      LoginApp.member => isArabic ? 'تمت إضافة العضو' : 'Member added',
      LoginApp.coach => isArabic ? 'تمت إضافة المدرب' : 'Trainer added',
      LoginApp.staff => isArabic ? 'تمت إضافة الموظف' : 'Staff member added',
    };
  }

  /// The password line the desk reads out or copies.
  String passwordText(bool isArabic) {
    if (_keepsTheirs) {
      final keeps = isArabic
          ? 'عنده حساب من قبل، هيدخل بكلمة المرور القديمة بتاعته.'
          : 'They already had an account. Their old password still applies.';
      return isArabic ? '$keeps لو ناسيها، ${_whereAnotherIs(true)}' : '$keeps If they forgot it, ${_whereAnotherIs(false)}';
    }
    if (!_hasPassword) {
      return isArabic ? 'كلمة المرور: اللي بيحددها الجيم' : 'Password: the one the gym sets';
    }
    return isArabic ? 'كلمة المرور: $initialPassword' : 'Password: $initialPassword';
  }

  /// "New password" is on a member's and a coach's page, and for a colleague in the staff list. There
  /// the owner may always make one, a manager only for reception.
  String _whereAnotherIs(bool isArabic) => switch ((app, isArabic)) {
        (LoginApp.staff, true) => 'المالك يقدر يعمل واحدة جديدة من صفحة الموظفين.',
        (LoginApp.staff, false) => 'the owner can make a new one on the Staff page.',
        (_, true) => 'اعمل واحدة جديدة من صفحته.',
        (_, false) => 'make a new one from their page.',
      };

  /// Said next to a password: this window is where the desk has it.
  String? sendNowText(bool isArabic) {
    if (!_hasPassword) return null;
    final sendIt = isArabic ? 'انسخها أو ابعتها دلوقتي.' : 'Copy it or send it now.';
    return isArabic ? '$sendIt لو ضاعت، ${_whereAnotherIs(true)}' : '$sendIt If it is lost, ${_whereAnotherIs(false)}';
  }

  /// Everything they need, for the Copy button.
  String copyText(bool isArabic) => [
        isArabic ? 'بيانات الدخول ل${app.ar}' : 'Login for the ${app.en}',
        isArabic ? 'الرابط: ${app.link}' : 'Link: ${app.link}',
        isArabic ? 'البريد الإلكتروني: $email' : 'Email: $email',
        passwordText(isArabic),
      ].join('\n');

  /// The message the desk sends them on WhatsApp: the app link, their email and their password.
  String messageText(bool isArabic) {
    final first = name.trim().split(' ').first;
    final hello = switch ((reason, isArabic)) {
      (LoginReason.newPassword, true) => 'أهلاً $first،\nدي بيانات دخولك الجديدة على ${app.ar}:',
      (LoginReason.newPassword, false) => 'Hello $first,\nHere is your new login for the ${app.en}:',
      (_, true) => 'أهلاً $first، نورت الجيم!\nحسابك على ${app.ar} جاهز:',
      (_, false) => 'Welcome $first!\nYour ${app.en} account is ready:',
    };
    final password = _keepsTheirs
        ? (isArabic ? 'أدخل بنفس كلمة المرور بتاعتك.' : 'Sign in with your current password.')
        : passwordText(isArabic);
    return [hello, app.link, isArabic ? 'البريد الإلكتروني: $email' : 'Email: $email', password].join('\n');
  }

  /// A WhatsApp chat with them, opening on [messageText]; null without a usable number.
  Uri? whatsApp(bool isArabic) {
    if (phone.replaceAll(RegExp(r'\D'), '').length < 10) return null;
    // %20, not '+': WhatsApp shows a '+' in the message literally.
    return Uri.parse('${whatsAppUri(phone)}?text=${Uri.encodeComponent(messageText(isArabic))}');
  }
}

/// Shows somebody's login details, with Copy and WhatsApp. It closes only on its Done button: a
/// tap beside it would lose a password before it is passed on.
/// [launch] opens the WhatsApp link (the real launcher unless a test replaces it).
Future<void> showFirstLoginDialog(BuildContext context, FirstLogin login,
        {Future<bool> Function(Uri link)? launch}) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FirstLoginDialog(login: login, launch: launch ?? _openExternally),
    );

Future<bool> _openExternally(Uri link) => launchUrl(link, mode: LaunchMode.externalApplication);

class _FirstLoginDialog extends StatelessWidget {
  final FirstLogin login;
  final Future<bool> Function(Uri link) launch;

  const _FirstLoginDialog({required this.login, required this.launch});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    // Android's Back would lose the password as a tap beside the dialog does.
    return PopScope(
      canPop: false,
      child: AlertDialog(
        key: const ValueKey('first-login-dialog'),
        icon: const Icon(Icons.check_circle, color: Colors.green, size: 40),
        title: Text(login.title(isArabic)),
        content: SingleChildScrollView(child: _details(context, isArabic)),
        actions: [
          FilledButton(
            key: const ValueKey('first-login-done'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(isArabic ? 'تم' : 'Done'),
          ),
        ],
      ),
    );
  }

  Widget _details(BuildContext context, bool isArabic) {
    final theme = Theme.of(context);
    final number = login.memberNumber?.trim() ?? '';
    final sendNow = login.sendNowText(isArabic);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(login.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        if (number.isNotEmpty) _line(isArabic ? 'رقم العضوية' : 'Member number', number),
        const SizedBox(height: 12),
        Text(isArabic ? 'يدخل ${login.app.ar} بالبيانات دي:' : 'They sign in to the ${login.app.en} with:',
            style: theme.textTheme.bodySmall),
        _line(isArabic ? 'البريد الإلكتروني' : 'Email', login.email),
        const SizedBox(height: 4),
        SelectableText(login.passwordText(isArabic), key: const ValueKey('first-login-password')),
        if (sendNow != null) ...[
          const SizedBox(height: 4),
          Text(sendNow, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
        ],
        const SizedBox(height: 16),
        _actions(context, isArabic),
      ],
    );
  }

  Widget _actions(BuildContext context, bool isArabic) {
    final link = login.whatsApp(isArabic);
    final messenger = ScaffoldMessenger.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          key: const ValueKey('first-login-copy'),
          icon: const Icon(Icons.copy, size: 18),
          label: Text(isArabic ? 'نسخ' : 'Copy'),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: login.copyText(isArabic)));
            messenger.showSnackBar(SnackBar(content: Text(isArabic ? 'اتنسخت البيانات' : 'Login details copied')));
          },
        ),
        if (link != null) ...[
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            key: const ValueKey('first-login-whatsapp'),
            icon: const Icon(Icons.chat_outlined, size: 18),
            label: Text(isArabic ? 'إرسال واتساب' : 'Send on WhatsApp'),
            onPressed: () => launch(link),
          ),
        ],
      ],
    );
  }

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Wrap(
          children: [
            Text('$label: '),
            // Emails and numbers read left-to-right even in Arabic.
            SelectableText(value, textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );
}
