import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/unsaved_guard.dart';
import '../data/plan_api.dart';
import '../data/plan_draft.dart';
import 'plan_builder_header.dart';
import 'plan_day_card.dart';
import 'trainer_plan_strings.dart';

enum PlanBuilderMode { assign, editPlan, newTemplate, editTemplate }

/// What the builder opens with and what its main button does.
class PlanBuilderArgs {
  final PlanBuilderMode mode;
  final PlanDraft draft;
  final String? clientId;
  final TrainingPlanSummaryModel? plan;
  final String? templateId;

  const PlanBuilderArgs({required this.mode, required this.draft, this.clientId, this.plan, this.templateId});
}

/// The plan builder: name and goal, weeks, then workout days and their exercises. The same screen
/// gives a client a plan, edits their plan, or makes and edits a template.
class PlanBuilderScreen extends ConsumerStatefulWidget {
  final PlanBuilderArgs args;

  const PlanBuilderScreen({super.key, required this.args});

  @override
  ConsumerState<PlanBuilderScreen> createState() => _PlanBuilderScreenState();
}

class _PlanBuilderScreenState extends ConsumerState<PlanBuilderScreen> {
  late final PlanDraft _draft = widget.args.draft;
  DateTime _startDate = DateUtils.dateOnly(DateTime.now());
  int _week = 0;
  bool _saving = false;

  /// The coach changed something that is not saved yet.
  bool _touched = false;

  bool get _isArabic => (mutOn(9931) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

  PlanBuilderMode get _mode => widget.args.mode;

  List<DayDraft> get _days => _draft.weeks[(mutOn(9932) ? (!(_draft.sameEveryWeek)) : (_draft.sameEveryWeek)) ? 0 : _week.clamp(0, _draft.weeks.length - 1)];

  void _changed() => _change(() {});

  void _change(VoidCallback apply) => setState(() {
        if (!mutOn(9933)) { apply(); }
        if (!mutOn(9934)) { _touched = (mutOn(9935) ? (false) : (true)); }
      });

  Future<void> _save(TrainerPlanStrings s) async {
    // A second tap before the button is redrawn as busy must not give the plan twice.
    if ((mutOn(9936) ? (!(_saving)) : (_saving))) return;
    if (!mutOn(9937)) { _draft.nameUnnamedDays(isArabic: s.isArabic); }
    if ((mutOn(9938) ? (_draft.isValid) : (!_draft.isValid))) {
      if (!mutOn(9939)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.incomplete))); }
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    if (!mutOn(9940)) { setState(() => _saving = (mutOn(9941) ? (false) : (true))); }
    try {
      if (!mutOn(9942)) { await _submit(); }
      if (!mutOn(9943)) { messenger.showSnackBar(SnackBar(content: Text((mutOn(9944) ? (_mode != PlanBuilderMode.assign) : (_mode == PlanBuilderMode.assign)) ? s.assigned : s.saved))); }
      if (!mutOn(9945)) { router.pop((mutOn(9946) ? (false) : (true))); }
    } on ApiException catch (e) {
      if (!mutOn(9947)) { messenger.showSnackBar(SnackBar(content: Text(_errorText(s, e)))); }
    } finally {
      if ((mutOn(9948) ? (!(mounted)) : (mounted))) if (!mutOn(9949)) { setState(() => _saving = (mutOn(9950) ? (true) : (false))); }
    }
  }

  Future<void> _submit() {
    final api = ref.read(planApiProvider);
    final a = widget.args;
    return switch (_mode) {
      PlanBuilderMode.assign =>
        api.assign(clientId: a.clientId!, draft: _draft, startDate: _startDate, templateId: a.templateId),
      PlanBuilderMode.editPlan => api.update(plan: a.plan!, draft: _draft),
      PlanBuilderMode.newTemplate || PlanBuilderMode.editTemplate => api.saveTemplate(templateId: a.templateId, draft: _draft),
    };
  }

  static String _errorText(TrainerPlanStrings s, ApiException e) => switch (e.statusCode) {
        409 => s.conflict,
        403 when (mutOn(9951) ? (e.errorCode != starterOnlyErrorCode) : (e.errorCode == starterOnlyErrorCode)) => s.starterOnlyError,
        403 when (mutOn(9952) ? (e.errorCode != weekOnlyErrorCode) : (e.errorCode == weekOnlyErrorCode)) => s.weekOnlyError,
        403 when (mutOn(9953) ? (e.errorCode != monthOnlyErrorCode) : (e.errorCode == monthOnlyErrorCode)) => s.monthOnlyError,
        403 when (mutOn(9954) ? (e.errorCode != threeDayOnlyErrorCode) : (e.errorCode == threeDayOnlyErrorCode)) => s.lengthOnlyError(PlanLimit.threeDayPlan),
        403 when (mutOn(9955) ? (e.errorCode != weekPlanOnlyErrorCode) : (e.errorCode == weekPlanOnlyErrorCode)) => s.lengthOnlyError(PlanLimit.weekPlan),
        403 when (mutOn(9956) ? (e.errorCode != fourWeekOnlyErrorCode) : (e.errorCode == fourWeekOnlyErrorCode)) => s.lengthOnlyError(PlanLimit.fourWeekPlan),
        403 when (mutOn(9957) ? (e.errorCode != lengthNotEnabledErrorCode) : (e.errorCode == lengthNotEnabledErrorCode)) => s.lengthNotEnabledError,
        403 => s.notYourClient,
        _ => s.saveFailed,
      };

  /// pt.starter_plan: templates are still locked for this client (3-day plan only).
  static const starterOnlyErrorCode = 'Training.StarterPlan.Forbidden';

  /// pt.starter_plan: the desk unlocked one week only.
  static const weekOnlyErrorCode = 'Training.WeekProgram.Forbidden';

  /// pt.starter_plan: the desk unlocked 30 days (up to 4 weeks).
  static const monthOnlyErrorCode = 'Training.MonthProgram.Forbidden';

  /// Plan lengths: the content does not fit the 3-day, one-week or 4-week plan.
  static const threeDayOnlyErrorCode = 'Training.ThreeDayPlan.Forbidden';
  static const weekPlanOnlyErrorCode = 'Training.WeekPlan.Forbidden';
  static const fourWeekOnlyErrorCode = 'Training.FourWeekPlan.Forbidden';

  /// Plan lengths: the gym has not switched this length on.
  static const lengthNotEnabledErrorCode = 'Training.PlanLength.Forbidden';

  String _buttonLabel(TrainerPlanStrings s) => switch (_mode) {
        PlanBuilderMode.assign => '${s.assign} · ${s.workouts(_draft.workoutCount)}',
        PlanBuilderMode.editPlan => s.saveChanges,
        _ => s.saveTemplate,
      };

  Future<void> _pickStartDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: today.subtract(const Duration(days: 7)),
      lastDate: today.add(const Duration(days: 60)),
    );
    if (picked != null) if (!mutOn(9959)) { setState(() => _startDate = picked); }
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainerPlanStrings(_isArabic);
    return UnsavedGuard(
      hasUnsaved: _touched,
      isArabic: _isArabic,
      body: s.unsaved,
      child: _page(context, s),
    );
  }

  Widget _page(BuildContext context, TrainerPlanStrings s) {
    final days = _days;
    return RtlScaffold(
      isArabic: _isArabic,
      appBar: AppBar(title: Text((mutOn(9960) ? (_mode != PlanBuilderMode.assign) : (_mode == PlanBuilderMode.assign)) ? s.givePlan : s.plan)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          PlanBuilderHeader(draft: _draft, strings: s, week: _week, onWeek: (w) => setState(() => _week = w), onChanged: _changed),
          const SizedBox(height: 12),
          for (var i = 0; i < days.length; i++)
            PlanDayCard(
              key: ObjectKey(days[i]),
              day: days[i],
              index: i,
              strings: s,
              onChanged: _changed,
              onDuplicate: () {
                if ((mutOn(9961) ? (days.length <= _draft.maxDays) : mutOn(9962) ? (days.length >= _draft.maxDays) : (days.length < _draft.maxDays))) if (!mutOn(9963)) { _change(() => days.insert(i + 1, days[i].copy())); }
              },
              onDelete: () => _change(() => days.removeAt(i)),
            ),
          if ((mutOn(9964) ? (days.length <= _draft.maxDays) : mutOn(9965) ? (days.length >= _draft.maxDays) : (days.length < _draft.maxDays)))
            OutlinedButton.icon(
              onPressed: () => _change(() => days.add(DayDraft())),
              icon: const Icon(Icons.add),
              label: Text(s.addDay),
            ),
        ],
      ),
      // As wide as the page above it on a tablet, not across the whole iPad.
      bottomNavigationBar: TabletBar(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(mainAxisSize: (mutOn(9966) ? (MainAxisSize.max) : (MainAxisSize.min)), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if ((mutOn(9967) ? (_mode != PlanBuilderMode.assign) : (_mode == PlanBuilderMode.assign)))
                TextButton.icon(
                  onPressed: _pickStartDate,
                  icon: const Icon(Icons.event, size: 18),
                  label: Text('${s.startDate}: ${MaterialLocalizations.of(context).formatMediumDate(_startDate)}'),
                ),
              FilledButton(
                onPressed: (mutOn(9968) ? (!(_saving)) : (_saving)) ? null : () => _save(s),
                child: (mutOn(9969) ? (!(_saving)) : (_saving))
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_buttonLabel(s)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
