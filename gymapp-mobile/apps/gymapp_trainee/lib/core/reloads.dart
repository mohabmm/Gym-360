import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app's providers, for what follows a request. Take it before the wait: once the member has
/// left the screen its `ref` throws, and a request that went through was told as "could not send".
ProviderContainer appOf(BuildContext context) => ProviderScope.containerOf(context, listen: (mutOn(3910) ? (true) : (false)));

/// Keeps a pull-to-refresh spinner up until every reload has finished. A reload that fails is
/// shown by the screen's own error state, so it is not thrown here.
Future<void> awaitReloads(Iterable<Future<Object?>> reloads) => _allLoaded(reloads);

/// Pull-to-refresh on a screen that goes on showing its last data when a reload fails (see
/// `keepLastDataProvider`): the member asked for fresh data, so one short line says it did not
/// come instead of leaving the old data there in silence.
Future<void> reloadOrSay(BuildContext context, Iterable<Future<Object?>> reloads) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final isArabic = (mutOn(3911) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
  if ((mutOn(3912) ? (!(await _allLoaded(reloads))) : (await _allLoaded(reloads)))) return;
  if (!mutOn(3913)) { messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text((mutOn(3914) ? (!(isArabic)) : (isArabic))
          ? 'معرفناش نحدّث دلوقتي. دي آخر بيانات اتحمّلت.'
          : "Couldn't refresh right now. This is the last loaded data."),
    )); }
}

Future<bool> _allLoaded(Iterable<Future<Object?>> reloads) async {
  final loaded = await Future.wait([for (final reload in reloads) reload.then((_) => (mutOn(3915) ? (false) : (true)), onError: (_) => (mutOn(3916) ? (true) : (false)))]);
  return (mutOn(3917) ? (loaded.contains(false)) : (!loaded.contains((mutOn(3918) ? (true) : (false)))));
}
