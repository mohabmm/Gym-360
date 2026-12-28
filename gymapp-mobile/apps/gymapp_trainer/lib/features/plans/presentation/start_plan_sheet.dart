import 'package:flutter/material.dart';

import '../data/plan_draft.dart';
import 'plan_length_choice.dart';
import 'plan_sources.dart';
import 'trainer_plan_strings.dart';

export 'plan_sources.dart' show StartChoice;

/// "Start blank" first, then the coach's own templates, the ready programs and the gym's templates.
/// pt.starter_plan [limit]: a starter plan is built blank or from a ready program's first days
/// and the templates show as locked; an unlocked one-week or 30-day program uses any template or
/// program, cut to fit.
/// Plan lengths ([lengths], pt.starter_plan off): see [PlanLengthChoice].
Future<StartChoice?> showStartPlanSheet(BuildContext context,
        {PlanLimit limit = PlanLimit.none, List<PlanLimit> lengths = const []}) =>
    showModalBottomSheet<StartChoice>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(heightFactor: 0.85, child: _StartPlanSheet(limit: limit, lengths: lengths)),
    );

class _StartPlanSheet extends StatefulWidget {
  final PlanLimit limit;
  final List<PlanLimit> lengths;

  const _StartPlanSheet({required this.limit, required this.lengths});

  @override
  State<_StartPlanSheet> createState() => _StartPlanSheetState();
}

class _StartPlanSheetState extends State<_StartPlanSheet> {
  late PlanLengthChoice _length = PlanLengthChoice(widget.lengths);

  bool get _isStarter => widget.lengths.isEmpty && widget.limit == PlanLimit.starter;

  TrainerPlanStrings get _s => TrainerPlanStrings(Localizations.localeOf(context).languageCode == 'ar');

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final limited = widget.lengths.isEmpty && widget.limit.isStarterFlow;
    return Directionality(
      textDirection: s.isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(limited ? s.limitTitle(widget.limit) : s.newPlan, style: Theme.of(context).textTheme.titleLarge),
          if (limited) Text(s.limitHint(widget.limit)),
          if (widget.lengths.length > 1)
            PlanLengthPicker(
              choice: _length,
              strings: s,
              onPick: (length) => setState(() => _length = _length.pick(length)),
            ),
          const SizedBox(height: 12),
          _blank(limited: limited),
          if (_isStarter) ...[
            const SizedBox(height: 16),
            Text(s.starterFromProgramHint, style: Theme.of(context).textTheme.bodySmall),
            _sources(onlyPrograms: true),
            const SizedBox(height: 16),
            _ProgramsLocked(strings: s),
          ] else
            _sources(),
        ],
      ),
    );
  }

  Widget _sources({bool onlyPrograms = false}) => PlanSources(
        length: _length,
        onlyPrograms: onlyPrograms,
        onPick: (choice) => Navigator.pop(context, choice),
      );

  Widget _blank({required bool limited}) {
    final length = _length.forBlank ?? widget.limit;
    return Card(
      child: ListTile(
        key: const ValueKey('start-blank'),
        leading: const Icon(Icons.edit_note),
        title: Text(limited ? _s.limitBlank(widget.limit) : _s.startBlank),
        subtitle: Text(limited || length.isLength ? _s.limitRules(length) : _s.startBlankHint),
        onTap: () => Navigator.pop(context, StartChoice.blank(length: _length.forBlank)),
      ),
    );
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
