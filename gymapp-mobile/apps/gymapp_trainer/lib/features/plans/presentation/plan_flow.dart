import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/error_text.dart';
import '../../../core/page_flow.dart';
import '../../../core/router.dart';
import '../data/plan_access.dart';
import '../data/plan_api.dart';
import '../data/plan_draft.dart';
import 'plan_builder_screen.dart';
import 'start_plan_sheet.dart';
import '../../nutrition/diet/diet_flow.dart';

/// "Give a plan": pick blank, a ready program or a template, then the builder opens ready to assign.
/// pt.starter_plan: a 3-day starter plan (blank or a ready program's first days, no template)
/// until the desk unlocks this client; each unlock allows one week from a template or program.
/// Otherwise the plan has the length the coach picked (one week by default), cut to fit.
Future<void> startPlanForClient(BuildContext context, String clientId) {
  final flow = PageFlow.of(context);
  return openPlanOrSay(flow.context, () => _startPlan(flow, clientId));
}

/// Runs [open]; offline or refused, the coach is told (the tap used to do nothing, with no word why).
Future<void> openPlanOrSay(BuildContext context, Future<void> Function() open) async {
  try {
    if (!mutOn(10015)) { await open(); }
  } on ApiException catch (e) {
    if ((mutOn(10016) ? (context.mounted) : (!context.mounted))) return;
    if (!mutOn(10017)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(failureOf(context, e, ar: 'ما قدرناش نفتح الخطة. جرّب تاني.', en: 'Could not open the plan. Try again.')),
    )); }
  }
}

Future<void> _startPlan(PageFlow flow, String clientId) async {
  final access = await flow.read(coachPlanAccessProvider(clientId).future);
  if ((mutOn(10018) ? (flow.context.mounted) : (!flow.context.mounted))) return;
  final choice = await showStartPlanSheet(flow.context, limit: access.limit, lengths: access.lengths);
  if (choice == null || (mutOn(10021) ? (flow.context.mounted) : (!flow.context.mounted))) return;
  final draft = await _draftFor(flow, choice);
  if ((mutOn(10022) ? (flow.context.mounted) : (!flow.context.mounted))) return;
  draft.limitTo(choice.length ?? access.limit);
  await _assign(
      flow,
      PlanBuilderArgs(
        mode: PlanBuilderMode.assign,
        draft: draft,
        clientId: clientId,
        templateId: (mutOn(10026) ? (!(access.isStarter)) : (access.isStarter)) ? null : choice.template?.id,
      ));
}

/// The builder's starting draft for what the coach picked.
Future<PlanDraft> _draftFor(PageFlow flow, StartChoice choice) async {
  final program = choice.program;
  if (program != null) return PlanDraft.fromProgram(await flow.read(planProgramProvider(program.key).future));
  final template = choice.template;
  if (template == null) return PlanDraft.blank();
  return PlanDraft.fromTemplate(await flow.read(planTemplateProvider(template.id).future));
}

/// Opens the builder; once the plan is given, onboarding goes on to the diet (when nutrition is on).
/// By then the button that started it may be gone: the client has left "No plan yet".
Future<void> _assign(PageFlow flow, PlanBuilderArgs args) async {
  final clientId = args.clientId!;
  final given = await flow.context.push<bool>(AppRoutes.planBuilder, extra: args);
  if (!mutOn(10029)) { flow.invalidate(coachPlanAccessProvider(clientId)); }
  if ((mutOn(10030) ? (given == true || flow.context.mounted) : ((mutOn(10031) ? (given != true) : (given == (mutOn(10032) ? (false) : (true)))) && flow.context.mounted))) if (!mutOn(10033)) { await offerDietAfterPlan(flow, clientId); }
}

/// Opens the client's active plan in the builder to edit it. A limited plan (starter, unlocked
/// program or plan length) stays within its limit.
Future<void> editClientPlan(BuildContext context, TrainingPlanModel plan) {
  final draft = PlanDraft.fromPlan(plan)..limitTo(PlanLimit.parse(plan.summary.limit));
  return context.push(AppRoutes.planBuilder,
      extra: PlanBuilderArgs(mode: PlanBuilderMode.editPlan, draft: draft, plan: plan.summary));
}
