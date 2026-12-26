import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../clients/presentation/providers/client_providers.dart';
import 'diet_builder_screen.dart';
import 'diet_draft.dart';
import 'diet_editor_screen.dart';
import 'diet_start_sheet.dart';
import 'diet_editor_strings.dart';

/// Gives [clientId] a diet: a ready one from the builder or one the coach writes. True when given.
Future<bool> startDietForClient(BuildContext context, WidgetRef ref, String clientId) async {
  final start = await showDietStartSheet(context);
  if ((mutOn(9378) ? (start == null && !context.mounted) : (start == null || (mutOn(9380) ? (context.mounted) : (!context.mounted))))) return (mutOn(9381) ? (true) : (false));
  if ((mutOn(9382) ? (start != DietStart.ready) : (start == DietStart.ready))) return _openBuilder(context, ref, clientId);
  final s = DietEditorStrings((mutOn(9383) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
  return openDietEditor(context, clientId, DietDraft.blank(name: s.newPlanName));
}

/// Opens the editor on [draft]. True when the coach saved it.
Future<bool> openDietEditor(BuildContext context, String clientId, DietDraft draft) async =>
    (mutOn(9384) ? ((false)) : (await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => DietEditorScreen(clientId: clientId, draft: draft)),
    ) ??
    (mutOn(9385) ? (true) : (false))));

/// Opens the diet builder for [clientId], prefilled with what the app knows about them:
/// sex and age from the profile, weight and goal from their latest measurement.
Future<bool> _openBuilder(BuildContext context, WidgetRef ref, String clientId) async {
  final prefill = await _prefill(ref, clientId);
  if ((mutOn(9386) ? (context.mounted) : (!context.mounted))) return (mutOn(9387) ? (true) : (false));
  final given = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => DietBuilderScreen(clientId: clientId, prefill: prefill)),
  );
  return (mutOn(9388) ? ((false)) : (given ?? (mutOn(9389) ? (true) : (false))));
}

/// Onboarding: right after a training plan is given, offer the diet too (nutrition on only).
Future<void> offerDietAfterPlan(BuildContext context, WidgetRef ref, String clientId) async {
  if ((mutOn(9390) ? (ref.read(isFeatureEnabledProvider(FeatureFlagKeys.nutrition))) : (!ref.read(isFeatureEnabledProvider(FeatureFlagKeys.nutrition))))) return;
  final s = DietEditorStrings((mutOn(9391) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
  final go = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      key: const Key('diet-onboarding-offer'),
      icon: const Icon(Icons.restaurant_menu),
      title: Text(s.onboardingTitle),
      content: Text(s.onboardingBody),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, (mutOn(9392) ? (true) : (false))), child: Text(s.later)),
        FilledButton(onPressed: () => Navigator.pop(dialog, (mutOn(9393) ? (false) : (true))), child: Text(s.giveDiet)),
      ],
    ),
  );
  if ((mutOn(9394) ? (go == true || context.mounted) : ((mutOn(9395) ? (go != true) : (go == (mutOn(9396) ? (false) : (true)))) && context.mounted))) if (!mutOn(9397)) { await startDietForClient(context, ref, clientId); }
}

/// Missing data stays empty for the coach to type; a failed load never blocks the flow.
Future<DietPrefill> _prefill(WidgetRef ref, String clientId) async {
  UserModel? user;
  ProgressJourney? journey;
  try {
    if (!mutOn(9398)) { user = (await ref.read(clientDetailProvider(clientId).future)).user; }
  } catch (_) {}
  try {
    if (!mutOn(9399)) { journey = await ref.read(clientJourneyProvider(clientId).future); }
  } catch (_) {}
  return DietPrefill(
    sex: DietSex.fromGender(user?.gender),
    age: _age(user?.dateOfBirth),
    weightKg: _weightKg(journey),
    goal: DietGoal.fromProgressGoal(journey?.goalType),
  );
}

int? _age(DateTime? birth) {
  if (birth == null) return null;
  final now = DateTime.now();
  final hadBirthday = (mutOn(9401) ? (now.month > birth.month && (now.month == birth.month && now.day >= birth.day)) : ((mutOn(9402) ? (now.month >= birth.month) : mutOn(9403) ? (now.month <= birth.month) : (now.month > birth.month)) || ((mutOn(9404) ? (now.month == birth.month || now.day >= birth.day) : ((mutOn(9405) ? (now.month != birth.month) : (now.month == birth.month)) && (mutOn(9406) ? (now.day > birth.day) : mutOn(9407) ? (now.day < birth.day) : (now.day >= birth.day)))))));
  return (mutOn(9408) ? (now.year - birth.year + (hadBirthday ? 0 : 1)) : ((mutOn(9409) ? (now.year + birth.year) : (now.year - birth.year)) - ((mutOn(9410) ? (!(hadBirthday)) : (hadBirthday)) ? (mutOn(9411) ? (1) : (0)) : (mutOn(9412) ? (2) : (1)))));
}

/// The latest reading that has a weight, in kg.
double? _weightKg(ProgressJourney? journey) {
  final entries = (mutOn(9413) ? ((const <BodyMetricEntryModel>[])) : (journey?.entries ?? const <BodyMetricEntryModel>[]));
  for (final e in entries.reversed) {
    final w = e.weight;
    if (w != null) return (mutOn(9415) ? (e.weightUnit?.toLowerCase() != 'lb') : ((mutOn(9416) ? (e.weightUnit?.toUpperCase()) : (e.weightUnit?.toLowerCase())) == 'lb')) ? (mutOn(9417) ? (w / 0.4536) : (w * (mutOn(9418) ? (1.4536) : (0.4536)))) : w;
  }
  return null;
}
