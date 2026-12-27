import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/page_flow.dart';
import '../../clients/presentation/providers/client_providers.dart';
import 'diet_builder_screen.dart';
import 'diet_draft.dart';
import 'diet_editor_screen.dart';
import 'diet_start_sheet.dart';
import 'diet_editor_strings.dart';

/// Gives [clientId] a diet: a ready one from the builder or one the coach writes. True when given.
Future<bool> startDietForClient(BuildContext context, String clientId) => _startDiet(PageFlow.of(context), clientId);

Future<bool> _startDiet(PageFlow flow, String clientId) async {
  final start = await showDietStartSheet(flow.context);
  if (start == null || !flow.mounted) return false;
  if (start == DietStart.ready) return _openBuilder(flow, clientId);
  final s = DietEditorStrings(flow.isArabic);
  return openDietEditor(flow.context, clientId, DietDraft.blank(name: s.newPlanName));
}

/// Opens the editor on [draft]. True when the coach saved it.
Future<bool> openDietEditor(BuildContext context, String clientId, DietDraft draft) async =>
    await PageFlow.of(context).push<bool>(DietEditorScreen(clientId: clientId, draft: draft)) ?? false;

/// Opens the diet builder for [clientId], prefilled with what the app knows about them:
/// sex and age from the profile, weight and goal from their latest measurement.
Future<bool> _openBuilder(PageFlow flow, String clientId) async {
  final prefill = await dietPrefillOf(flow, clientId);
  if (!flow.mounted) return false;
  return await flow.push<bool>(DietBuilderScreen(clientId: clientId, prefill: prefill)) ?? false;
}

/// Onboarding: right after a training plan is given, offer the diet too (nutrition on only).
Future<void> offerDietAfterPlan(PageFlow flow, String clientId) async {
  if (!flow.read(isFeatureEnabledProvider(FeatureFlagKeys.nutrition))) return;
  final s = DietEditorStrings(flow.isArabic);
  final go = await showDialog<bool>(
    context: flow.context,
    builder: (dialog) => AlertDialog(
      key: const Key('diet-onboarding-offer'),
      icon: const Icon(Icons.restaurant_menu),
      title: Text(s.onboardingTitle),
      content: Text(s.onboardingBody),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(s.later)),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(s.giveDiet)),
      ],
    ),
  );
  if (go == true && flow.mounted) await _startDiet(flow, clientId);
}

/// What the calculator starts with. Missing data stays empty for the coach to type; a failed load
/// never blocks the flow.
Future<DietPrefill> dietPrefillOf(PageFlow flow, String clientId) async {
  UserModel? user;
  ProgressJourney? journey;
  try {
    user = (await flow.read(clientDetailProvider(clientId).future)).user;
  } catch (_) {}
  try {
    journey = await flow.read(clientJourneyProvider(clientId).future);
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
  final hadBirthday = now.month > birth.month || (now.month == birth.month && now.day >= birth.day);
  return now.year - birth.year - (hadBirthday ? 0 : 1);
}

/// The latest reading that has a weight, in kg.
double? _weightKg(ProgressJourney? journey) {
  final entries = journey?.entries ?? const <BodyMetricEntryModel>[];
  for (final e in entries.reversed) {
    final w = e.weight;
    if (w != null) return e.weightUnit?.toLowerCase() == 'lb' ? w * 0.4536 : w;
  }
  return null;
}
