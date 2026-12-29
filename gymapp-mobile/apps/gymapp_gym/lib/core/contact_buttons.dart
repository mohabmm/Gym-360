import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// wa.me link for an Egyptian number: digits only, local 01x… becomes 201x….
Uri whatsAppUri(String phone) {
  var digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('0')) digits = '2$digits';
  return Uri.parse('https://wa.me/$digits');
}

/// "Call" and "WhatsApp" for a person's phone; nothing for somebody without one. Wraps to a second
/// line on a narrow phone with large text.
class ContactButtons extends StatelessWidget {
  final String? phone;

  const ContactButtons(this.phone, {super.key});

  @override
  Widget build(BuildContext context) {
    final number = phone?.trim() ?? '';
    if (number.isEmpty) return const SizedBox.shrink();
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Wrap(children: [
      TextButton.icon(
        icon: const Icon(Icons.call_outlined, size: 18),
        label: Text(isArabic ? 'اتصال' : 'Call'),
        onPressed: () => launchUrl(Uri(scheme: 'tel', path: number)),
      ),
      TextButton.icon(
        icon: const Icon(Icons.chat_outlined, size: 18),
        label: Text(isArabic ? 'واتساب' : 'WhatsApp'),
        onPressed: () => launchUrl(whatsAppUri(number), mode: LaunchMode.externalApplication),
      ),
    ]);
  }
}
