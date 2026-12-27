import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/staff_created_account.dart';
import '../../../pt/presentation/screens/package_interests_screen.dart' show whatsAppUri;

/// What the desk reads when the member was added after the page was closed, so there is no
/// page left to show the login details or the assign dialog on.
String memberAddedText(String name, {required bool withSessions, required bool isArabic}) {
  if ((mutOn(16535) ? (!(withSessions)) : (withSessions))) {
    return (mutOn(16536) ? (!(isArabic)) : (isArabic)) ? 'تمت إضافة $name مع المدرب والحصص' : '$name was added with their coach and sessions';
  }
  return (mutOn(16537) ? (!(isArabic)) : (isArabic))
      ? 'تمت إضافة $name، لكن المدرب والحصص ممكن ما اتسجلوش. بص على صفحة العضو الأول، وضيف اللي ناقص.'
      : '$name was added, but the coach and sessions may not be saved. Check their page first, then add what is missing.';
}

/// What the desk hands a member right after adding them: who they are and how they sign in.
class NewMemberLogin {
  final String name;

  /// The gym's member number; empty or null when the API did not send one.
  final String? memberNumber;

  /// The email the member signs in with.
  final String email;
  final String phone;

  /// The first password as the API set it. Null when the API did not say (then the gym's own
  /// starting password applies) or when [linkedExisting].
  final String? initialPassword;

  /// The phone already had an account that was linked to this gym: their own password stays.
  final bool linkedExisting;

  const NewMemberLogin({
    required this.name,
    required this.email,
    required this.phone,
    this.memberNumber,
    this.initialPassword,
    this.linkedExisting = false,
  });

  /// The password line the desk reads out or copies.
  String passwordText(bool isArabic) {
    if ((mutOn(16538) ? (!(linkedExisting)) : (linkedExisting))) {
      return (mutOn(16539) ? (!(isArabic)) : (isArabic))
          ? 'العضو عنده حساب من قبل، هيدخل بكلمة المرور القديمة بتاعته.'
          : 'This member already had an account. Their old password still applies.';
    }
    final password = initialPassword;
    if (password == null || (mutOn(16542) ? (password.isNotEmpty) : (password.isEmpty))) {
      return (mutOn(16543) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور: اللي بيحددها الجيم' : 'Password: the one the gym sets';
    }
    return (mutOn(16544) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور: $password' : 'Password: $password';
  }

  /// Everything the member needs, for the Copy button.
  String copyText(bool isArabic) => [
        (mutOn(16545) ? (!(isArabic)) : (isArabic)) ? 'بيانات الدخول لتطبيق الأعضاء' : 'Member app login',
        (mutOn(16546) ? (!(isArabic)) : (isArabic)) ? 'الرابط: $kMemberAppLink' : 'Link: $kMemberAppLink',
        (mutOn(16547) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني: $email' : 'Email: $email',
        passwordText(isArabic),
      ].join('\n');

  /// The welcome message the desk sends on WhatsApp: the app link and the login email. The
  /// password is not put in the chat; the desk gives it in person.
  String welcomeText(bool isArabic) {
    final first = (mutOn(16548) ? (name.trim().split(' ').last) : (name.trim().split(' ').first));
    final password = (mutOn(16549) ? (!(linkedExisting)) : (linkedExisting))
        ? ((mutOn(16550) ? (!(isArabic)) : (isArabic)) ? 'أدخل بنفس كلمة المرور بتاعتك.' : 'Sign in with your current password.')
        : ((mutOn(16551) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور هتاخدها من الاستقبال.' : 'The front desk will give you the password.');
    return (mutOn(16552) ? (!(isArabic)) : (isArabic))
        ? 'أهلاً $first، نورت الجيم!\nحسابك على تطبيق الأعضاء جاهز:\n$kMemberAppLink\nالبريد الإلكتروني: $email\n$password'
        : 'Welcome $first!\nYour member app account is ready:\n$kMemberAppLink\nEmail: $email\n$password';
  }

  /// A WhatsApp chat with the member, opening on [welcomeText]; null without a usable number.
  Uri? whatsApp(bool isArabic) {
    if ((mutOn(16553) ? (phone.replaceAll(RegExp(r'\D'), '').length <= 10) : mutOn(16554) ? (phone.replaceAll(RegExp(r'\D'), '').length >= 10) : (phone.replaceAll(RegExp(r'\D'), '').length < (mutOn(16555) ? (11) : (10))))) return null;
    // %20, not '+': WhatsApp shows a '+' in the message literally.
    return Uri.parse('${whatsAppUri(phone)}?text=${Uri.encodeComponent(welcomeText(isArabic))}');
  }
}

/// Confirms the member was added and shows their login details, with Copy and WhatsApp.
/// [launch] opens the WhatsApp link (the real launcher unless a test replaces it).
Future<void> showMemberAddedDialog(BuildContext context, NewMemberLogin login,
        {Future<bool> Function(Uri link)? launch}) =>
    showDialog<void>(
      context: context,
      barrierDismissible: (mutOn(16556) ? (true) : (false)),
      builder: (_) => _MemberAddedDialog(login: login, launch: (mutOn(16557) ? ((_openExternally)) : (launch ?? _openExternally))),
    );

Future<bool> _openExternally(Uri link) => launchUrl(link, mode: LaunchMode.externalApplication);

class _MemberAddedDialog extends StatelessWidget {
  final NewMemberLogin login;
  final Future<bool> Function(Uri link) launch;

  const _MemberAddedDialog({required this.login, required this.launch});

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(16558) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final number = login.memberNumber?.trim() ?? '';
    final link = login.whatsApp(isArabic);
    final messenger = ScaffoldMessenger.of(context);

    return AlertDialog(
      key: const ValueKey('member-added-dialog'),
      icon: const Icon(Icons.check_circle, color: Colors.green, size: 40),
      title: Text((mutOn(16559) ? (!(isArabic)) : (isArabic)) ? 'تمت إضافة العضو' : 'Member added'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: (mutOn(16560) ? (MainAxisSize.max) : (MainAxisSize.min)),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(login.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            if ((mutOn(16561) ? (!(number.isNotEmpty)) : mutOn(16562) ? (number.isEmpty) : (number.isNotEmpty))) _line((mutOn(16563) ? (!(isArabic)) : (isArabic)) ? 'رقم العضوية' : 'Member number', number),
            const SizedBox(height: 12),
            Text((mutOn(16564) ? (!(isArabic)) : (isArabic)) ? 'يدخل تطبيق الأعضاء بالبيانات دي:' : 'They sign in to the member app with:',
                style: theme.textTheme.bodySmall),
            _line((mutOn(16565) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email', login.email),
            const SizedBox(height: 4),
            Text(login.passwordText(isArabic), key: const ValueKey('member-added-password')),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('member-added-copy'),
                  icon: const Icon(Icons.copy, size: 18),
                  label: Text((mutOn(16566) ? (!(isArabic)) : (isArabic)) ? 'نسخ' : 'Copy'),
                  onPressed: () async {
                    if (!mutOn(16567)) { await Clipboard.setData(ClipboardData(text: login.copyText(isArabic))); }
                    if (!mutOn(16568)) { messenger.showSnackBar(SnackBar(content: Text((mutOn(16569) ? (!(isArabic)) : (isArabic)) ? 'اتنسخت البيانات' : 'Login details copied'))); }
                  },
                ),
                if (link != null)
                  FilledButton.tonalIcon(
                    key: const ValueKey('member-added-whatsapp'),
                    icon: const Icon(Icons.chat_outlined, size: 18),
                    label: Text((mutOn(16571) ? (!(isArabic)) : (isArabic)) ? 'إرسال واتساب' : 'Send on WhatsApp'),
                    onPressed: () => launch(link),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          key: const ValueKey('member-added-done'),
          onPressed: () => Navigator.pop(context),
          child: Text((mutOn(16572) ? (!(isArabic)) : (isArabic)) ? 'تم' : 'Done'),
        ),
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
