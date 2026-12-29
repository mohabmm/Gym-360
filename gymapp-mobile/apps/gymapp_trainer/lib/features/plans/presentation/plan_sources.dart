import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../data/plan_api.dart';
import '../data/plan_draft.dart';
import 'plan_length_choice.dart';
import 'plan_template_tile.dart';
import 'ready_programs_section.dart';
import 'trainer_plan_strings.dart';

/// What the coach picked to start a plan from: nothing (blank), a ready program or a template,
/// and the plan length when the coach could pick one ([length], null otherwise).
class StartChoice {
  final PlanTemplateSummaryModel? template;
  final PlanProgramSummaryModel? program;
  final PlanLimit? length;

  const StartChoice.blank({this.length})
      : template = null,
        program = null;

  const StartChoice.template(PlanTemplateSummaryModel this.template, {this.length}) : program = null;

  const StartChoice.program(PlanProgramSummaryModel this.program, {this.length}) : template = null;
}

/// Everything a plan or a session can start from. The coach's own templates come first: what they
/// saved is what they look for. Then the ready programs and the gym's templates.
class PlanSources extends ConsumerWidget {
  final ValueChanged<StartChoice> onPick;
  final PlanLengthChoice length;

  /// Without the templates (pt.starter_plan keeps them locked).
  final bool onlyPrograms;

  const PlanSources({super.key, required this.onPick, this.length = const PlanLengthChoice([]), this.onlyPrograms = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = TrainerPlanStrings(Localizations.localeOf(context).languageCode == 'ar');
    final programs = ReadyProgramsSection(
      strings: s,
      cutTo: (p) => length.cutTo(p.durationWeeks),
      onTap: (p) => onPick(StartChoice.program(p, length: length.forWeeks(p.durationWeeks))),
    );
    if (onlyPrograms) return programs;
    final templates = ref.watch(planTemplatesProvider);
    final list = templates.valueOrNull ?? const <PlanTemplateSummaryModel>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PlanTemplatesSection(title: s.myTemplates, templates: list.own, tile: (t) => _tile(t, s)),
      const SizedBox(height: 16),
      programs,
      const SizedBox(height: 4),
      PlanTemplatesSection(title: s.gymTemplates, templates: list.gyms, tile: (t) => _tile(t, s)),
      if (!templates.hasValue) _notLoaded(ref, hasFailed: templates.hasError),
    ]);
  }

  Widget _tile(PlanTemplateSummaryModel t, TrainerPlanStrings s) => PlanTemplateTile(
        template: t,
        strings: s,
        cutTo: length.cutTo(t.durationWeeks),
        onTap: () => onPick(StartChoice.template(t, length: length.forWeeks(t.durationWeeks))),
      );

  Widget _notLoaded(WidgetRef ref, {required bool hasFailed}) => hasFailed
      ? PlansLoadFailed(onRetry: () => ref.invalidate(planTemplatesProvider))
      : const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
}
