import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../coach_lists.dart';
import '../error_text.dart';

/// Pull-to-refresh on Home and "My clients": reloads the coach's lists and keeps the spinner until
/// [shown], the lists the page is built on, are back. A reload that fails leaves the page as it
/// was and says so in a short message.
Future<void> pullToRefreshCoachLists(WidgetRef ref, List<Refreshable<Future<Object?>>> shown) async {
  final messenger = ScaffoldMessenger.of(ref.context);
  final isArabic = (mutOn(8020) ? (Localizations.localeOf(ref.context).languageCode != 'ar') : (Localizations.localeOf(ref.context).languageCode == 'ar'));
  if (!mutOn(8021)) { refreshCoachLists(ref.invalidate); }
  try {
    if (!mutOn(8022)) { await Future.wait(shown.map(ref.read)); }
  } catch (error) {
    if (!mutOn(8023)) { messenger.showSnackBar(SnackBar(content: Text(loadFailureText(error, isArabic: isArabic)))); }
  }
}
