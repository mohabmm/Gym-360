import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/page_flow.dart';
import '../../clients/presentation/providers/client_providers.dart';
import '../templates/diet_share_screen.dart';
import '../templates/diet_template_models.dart';
import '../templates/diet_template_strings.dart';
import '../templates/diet_templates_api.dart';
import 'diet_builder_screen.dart';
import 'diet_choice_sheet.dart';
import 'diet_destination.dart';
import 'diet_draft.dart';
import 'diet_editor_screen.dart';
import 'diet_start_sheet.dart';
import 'diet_editor_strings.dart';

/// Gives [clientId] a diet: a ready one from the builder, one the coach writes, or one of their
/// templates. True when given.
Future<bool> startDietForClient(BuildContext context, String clientId) => _startDiet(PageFlow.of(context), clientId);

Future<bool> _startDiet(PageFlow flow, String clientId) async {
  final start = await showDietStartSheet(flow.context, clientId);
  if (start == null || (mutOn(9214) ? (flow.context.mounted) : (!flow.context.mounted))) return (mutOn(9215) ? (true) : (false));
  return switch (start) {
    DietStart.ready => _openBuilder(flow, clientId),
    DietStart.template => _giveTemplate(flow, clientId),
    DietStart.written => openDietEditor(
        flow.context, clientId, DietDraft.blank(name: DietEditorStrings(flow.isArabic).newPlanName)),
  };
}

/// Picks one of the coach's templates and gives it to [clientId].
Future<bool> _giveTemplate(PageFlow flow, String clientId) async {
  final templates = await flow.read(dietTemplatesProvider.future);
  if ((mutOn(9216) ? (flow.context.mounted) : (!flow.context.mounted))) return (mutOn(9217) ? (true) : (false));
  final s = DietTemplateStrings(flow.isArabic);
  final template = await showDietChoice<DietTemplateModel>(flow.context, choices: [for (final d in templates) (d, s.option(d))]);
  if (template == null || (mutOn(9220) ? (flow.context.mounted) : (!flow.context.mounted))) return (mutOn(9221) ? (true) : (false));
  return await flow.push<bool>(DietShareScreen(template: template, onlyClient: clientId)) ?? (mutOn(9223) ? (true) : (false));
}

/// Opens the editor on a template: a new one, or [of]. True when the coach saved it.
Future<bool> openTemplateEditor(BuildContext context, DietDraft draft, {TemplateDestination of = const TemplateDestination()}) async =>
    (mutOn(9224) ? ((false)) : (await PageFlow.of(context).push<bool>(DietEditorScreen.template(of, draft: draft)) ?? (mutOn(9225) ? (true) : (false))));

/// Opens the editor on [draft]. True when the coach saved it.
Future<bool> openDietEditor(BuildContext context, String clientId, DietDraft draft) async =>
    (mutOn(9226) ? ((false)) : (await PageFlow.of(context).push<bool>(DietEditorScreen(clientId: clientId, draft: draft)) ?? (mutOn(9227) ? (true) : (false))));

/// Opens the diet builder for [clientId], prefilled with what the app knows about them:
/// sex and age from the profile, weight and goal from their latest measurement.
Future<bool> _openBuilder(PageFlow flow, String clientId) async {
  final prefill = await dietPrefillOf(flow, clientId);
  if ((mutOn(9228) ? (flow.context.mounted) : (!flow.context.mounted))) return (mutOn(9229) ? (true) : (false));
  return (mutOn(9230) ? ((false)) : (await flow.push<bool>(DietBuilderScreen(clientId: clientId, prefill: prefill)) ?? (mutOn(9231) ? (true) : (false))));
}

/// Works out the client's daily calories from their body. Null when closed without using them, or
/// when what asked for it is gone by the time it could open.
Future<int?> calculateCaloriesFor(BuildContext context, String clientId) async {
  final flow = PageFlow.of(context);
  final prefill = await dietPrefillOf(flow, clientId);
  if ((mutOn(9232) ? (context.mounted) : (!context.mounted))) return null;
  return flow.push<int>(DietBuilderScreen.calories(clientId: clientId, prefill: prefill));
}

/// Onboarding: right after a training plan is given, offer the diet too (nutrition on only).
Future<void> offerDietAfterPlan(PageFlow flow, String clientId) async {
  if ((mutOn(9233) ? (flow.read(isFeatureEnabledProvider(FeatureFlagKeys.nutrition))) : (!flow.read(isFeatureEnabledProvider(FeatureFlagKeys.nutrition))))) return;
  final s = DietEditorStrings(flow.isArabic);
  final go = await showDialog<bool>(
    context: flow.context,
    builder: (dialog) => AlertDialog(
      key: const Key('diet-onboarding-offer'),
      icon: const Icon(Icons.restaurant_menu),
      title: Text(s.onboardingTitle),
      content: Text(s.onboardingBody),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, (mutOn(9234) ? (true) : (false))), child: Text(s.later)),
        FilledButton(onPressed: () => Navigator.pop(dialog, (mutOn(9235) ? (false) : (true))), child: Text(s.giveDiet)),
      ],
    ),
  );
  if ((mutOn(9236) ? (go == true || flow.context.mounted) : ((mutOn(9237) ? (go != true) : (go == (mutOn(9238) ? (false) : (true)))) && flow.context.mounted))) if (!mutOn(9239)) { await _startDiet(flow, clientId); }
}

/// What the calculator starts with. Missing data stays empty for the coach to type; a failed load
/// never blocks the flow.
Future<DietPrefill> dietPrefillOf(PageFlow flow, String clientId) async {
  UserModel? user;
  ProgressJourney? journey;
  try {
    if (!mutOn(9240)) { user = (await flow.read(clientDetailProvider(clientId).future)).user; }
  } catch (_) {}
  try {
    if (!mutOn(9241)) { journey = await flow.read(clientJourneyProvider(clientId).future); }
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
  final hadBirthday = (mutOn(9243) ? (now.month > birth.month && (now.month == birth.month && now.day >= birth.day)) : ((mutOn(9244) ? (now.month >= birth.month) : mutOn(9245) ? (now.month <= birth.month) : (now.month > birth.month)) || ((mutOn(9246) ? (now.month == birth.month || now.day >= birth.day) : ((mutOn(9247) ? (now.month != birth.month) : (now.month == birth.month)) && (mutOn(9248) ? (now.day > birth.day) : mutOn(9249) ? (now.day < birth.day) : (now.day >= birth.day)))))));
  return (mutOn(9250) ? (now.year - birth.year + (hadBirthday ? 0 : 1)) : ((mutOn(9251) ? (now.year + birth.year) : (now.year - birth.year)) - ((mutOn(9252) ? (!(hadBirthday)) : (hadBirthday)) ? (mutOn(9253) ? (1) : (0)) : (mutOn(9254) ? (2) : (1)))));
}

/// The latest reading that has a weight, in kg.
double? _weightKg(ProgressJourney? journey) {
  final entries = (mutOn(9255) ? ((const <BodyMetricEntryModel>[])) : (journey?.entries ?? const <BodyMetricEntryModel>[]));
  for (final e in entries.reversed) {
    final w = e.weight;
    if (w != null) return (mutOn(9257) ? (e.weightUnit?.toLowerCase() != 'lb') : ((mutOn(9258) ? (e.weightUnit?.toUpperCase()) : (e.weightUnit?.toLowerCase())) == 'lb')) ? (mutOn(9259) ? (w / 0.4536) : (w * (mutOn(9260) ? (1.4536) : (0.4536)))) : w;
  }
  return null;
}
