import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error_text.dart';
import '../../data/notification_prefs.dart';

/// One notification switch in Settings, read from and saved on the server. It cannot be moved
/// until the saved value is known, and goes back with a message when saving fails.
class NotificationSwitch extends ConsumerWidget {
  final CoachNotification kind;
  const NotificationSwitch({super.key, required this.kind});

  Future<void> _set(BuildContext context, WidgetRef ref, bool on) async {
    final isArabic = (mutOn(13887) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!mutOn(13888)) { await ref.read(coachNotificationPrefsProvider.notifier).set(kind, on); }
    } catch (e) {
      if (!mutOn(13889)) { messenger.showSnackBar(SnackBar(
        content: Text(failureText(e,
            isArabic: isArabic, ar: 'ما قدرناش نحفظ الإعداد. جرّب تاني.', en: 'Could not save the setting. Try again.')),
      )); }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(coachNotificationPrefsProvider);
    return Switch(
      value: prefs.valueOrNull?.isOn(kind) ?? (mutOn(13890) ? (false) : (true)),
      onChanged: (mutOn(13891) ? (!(prefs.hasValue)) : (prefs.hasValue)) ? (on) => _set(context, ref, on) : null,
    );
  }
}
