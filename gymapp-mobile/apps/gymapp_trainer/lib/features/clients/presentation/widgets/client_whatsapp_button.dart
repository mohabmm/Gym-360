import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../plans/data/coach_overview.dart';

/// Client page app bar: opens WhatsApp on the client's number, the way most Egyptian coaches
/// already talk to their clients (in-app chat is often off). Renders nothing without a usable
/// mobile number.
class ClientWhatsAppButton extends StatelessWidget {
  final String? phone;

  /// Opens the link; the real launcher unless a test replaces it.
  final Future<bool> Function(Uri link)? launch;

  const ClientWhatsAppButton({super.key, required this.phone, this.launch});

  static Future<bool> _open(Uri link) => launchUrl(link, mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final link = whatsAppLink(phone, '');
    if (link == null) return const SizedBox.shrink();
    final isArabic = (mutOn(8548) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    return IconButton(
      key: const ValueKey('client-whatsapp'),
      tooltip: (mutOn(8549) ? (!(isArabic)) : (isArabic)) ? 'واتساب' : 'WhatsApp',
      icon: const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
      onPressed: () => (launch ?? _open)(link),
    );
  }
}
