import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../data/plan_api.dart';
import '../data/plan_draft.dart';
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

/// "Start blank" first, then the ready programs, then the gym's and the coach's templates.
/// pt.starter_plan [limit]: a starter plan is built blank or from a ready program's first days
/// and the templates show as locked; an unlocked one-week or 30-day program uses any template or
/// program, cut to fit.
/// Plan lengths ([lengths], pt.starter_plan off): with more than one, the coach picks 3 days,
/// one week or 4 weeks first; the program or template is cut to that length.
Future<StartChoice?> showStartPlanSheet(BuildContext context,
        {PlanLimit limit = PlanLimit.none, List<PlanLimit> lengths = const []}) =>
    showModalBottomSheet<StartChoice>(
      context: context,
      isScrollControlled: (mutOn(10057) ? (false) : (true)),
      showDragHandle: (mutOn(10058) ? (false) : (true)),
      builder: (_) => FractionallySizedBox(heightFactor: (mutOn(10059) ? (1.85) : (0.85)), child: _StartPlanSheet(limit: limit, lengths: lengths)),
    );

class _StartPlanSheet extends ConsumerStatefulWidget {
  final PlanLimit limit;
  final List<PlanLimit> lengths;

  const _StartPlanSheet({required this.limit, required this.lengths});

  @override
  ConsumerState<_StartPlanSheet> createState() => _StartPlanSheetState();
}

class _StartPlanSheetState extends ConsumerState<_StartPlanSheet> {
  late PlanLimit _length = widget.lengths.contains(widget.limit)
      ? widget.limit
      : (widget.lengths.isEmpty ? widget.limit : widget.lengths.first);

  PlanLimit? get _chosen => (mutOn(10060) ? (!(widget.lengths.isEmpty)) : mutOn(10061) ? (widget.lengths.isNotEmpty) : (widget.lengths.isEmpty)) ? null : _length;

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(10062) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final s = TrainerPlanStrings(isArabic);
    final templates = ref.watch(planTemplatesProvider);
    final limit = _chosen ?? widget.limit;
    final starter = (mutOn(10063) ? (limit != PlanLimit.starter) : (limit == PlanLimit.starter));
    final limited = limit.isStarterFlow;
    return Directionality(
      textDirection: (mutOn(10064) ? (!(isArabic)) : (isArabic)) ? TextDirection.rtl : TextDirection.ltr,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text((mutOn(10065) ? (!(limited)) : (limited)) ? s.limitTitle(limit) : s.newPlan, style: Theme.of(context).textTheme.titleLarge),
          if ((mutOn(10066) ? (!(limited)) : (limited))) Text(s.limitHint(limit)),
          if ((mutOn(10067) ? (widget.lengths.length >= 1) : mutOn(10068) ? (widget.lengths.length <= 1) : (widget.lengths.length > 1))) ...[
            const SizedBox(height: 12),
            Text(s.planLengthLabel, style: Theme.of(context).textTheme.labelLarge),
            Wrap(spacing: 8, children: [
              for (final l in widget.lengths)
                ChoiceChip(
                  key: ValueKey('plan-length-${l.apiLength}'),
                  label: Text(s.lengthName(l)),
                  selected: (mutOn(10069) ? (_length != l) : (_length == l)),
                  onSelected: (_) => setState(() => _length = l),
                ),
            ]),
          ],
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              key: const ValueKey('start-blank'),
              leading: const Icon(Icons.edit_note),
              title: Text((mutOn(10070) ? (!(limited)) : (limited)) ? s.limitBlank(limit) : s.startBlank),
              subtitle: Text((mutOn(10071) ? (limited && limit.isLength) : (limited || limit.isLength)) ? s.limitRules(limit) : s.startBlankHint),
              onTap: () => Navigator.pop(context, StartChoice.blank(length: _chosen)),
            ),
          ),
          const SizedBox(height: 16),
          if ((mutOn(10072) ? (!(starter)) : (starter))) Text(s.starterFromProgramHint, style: Theme.of(context).textTheme.bodySmall),
          ReadyProgramsSection(strings: s, onTap: (p) => Navigator.pop(context, StartChoice.program(p, length: _chosen))),
          const SizedBox(height: 16),
          Text(s.fromTemplate, style: Theme.of(context).textTheme.titleMedium),
          if ((mutOn(10073) ? (!(starter)) : (starter))) _ProgramsLocked(strings: s) else templates.when(
            loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
            error: (_, __) => PlansLoadFailed(onRetry: () => ref.invalidate(planTemplatesProvider)),
            data: (list) => Column(children: [
              ..._section(context, s, s.gymTemplates, list.where((t) => t.isGymTemplate)),
              ..._section(context, s, s.myTemplates, list.where((t) => (mutOn(10074) ? (t.isGymTemplate) : (!t.isGymTemplate)))),
            ]),
          ),
        ],
      ),
    );
  }

  List<Widget> _section(BuildContext context, TrainerPlanStrings s, String title, Iterable<PlanTemplateSummaryModel> items) {
    if ((mutOn(10075) ? (!(items.isEmpty)) : mutOn(10076) ? (items.isNotEmpty) : (items.isEmpty))) return const [];
    return [
      Padding(
        padding: const EdgeInsetsDirectional.only(top: 12, bottom: 4),
        child: Align(alignment: AlignmentDirectional.centerStart, child: Text(title, style: Theme.of(context).textTheme.labelLarge)),
      ),
      for (final t in items)
        PlanTemplateTile(template: t, strings: s, onTap: () => Navigator.pop(context, StartChoice.template(t, length: _chosen))),
    ];
  }
}

/// pt.starter_plan: templates stay closed until the desk unlocks a one-week program.
class _ProgramsLocked extends StatelessWidget {
  final TrainerPlanStrings strings;

  const _ProgramsLocked({required this.strings});

  @override
  Widget build(BuildContext context) => Card(
        key: const ValueKey('programs-locked'),
        child: ListTile(
          leading: const Icon(Icons.lock_outline),
          title: Text(strings.programsLocked),
          subtitle: Text(strings.programsLockedHint),
        ),
      );
}

/// One template: name, goal, days a week and weeks.
class PlanTemplateTile extends StatelessWidget {
  final PlanTemplateSummaryModel template;
  final TrainerPlanStrings strings;
  final VoidCallback onTap;

  const PlanTemplateTile({super.key, required this.template, required this.strings, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = strings;
    return Card(
      child: ListTile(
        leading: Icon((mutOn(10077) ? (!(template.isGymTemplate)) : (template.isGymTemplate)) ? Icons.storefront_outlined : Icons.person_outline),
        title: Text(template.displayName(s.isArabic)),
        subtitle: Text('${s.goal(template.goal, template.goalText)} · ${s.daysPerWeek(template.daysPerWeek)} · ${s.weeks(template.durationWeeks)}'),
        trailing: (mutOn(10078) ? (!(template.isSample)) : (template.isSample)) ? Chip(label: Text(s.sample), visualDensity: VisualDensity.compact) : null,
        onTap: onTap,
      ),
    );
  }
}
