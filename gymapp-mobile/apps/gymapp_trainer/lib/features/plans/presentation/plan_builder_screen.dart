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

  bool get _isArabic => (mutOn(10011) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

  PlanBuilderMode get _mode => widget.args.mode;

  List<DayDraft> get _days => _draft.weeks[(mutOn(10012) ? (!(_draft.sameEveryWeek)) : (_draft.sameEveryWeek)) ? 0 : _week.clamp(0, _draft.weeks.length - 1)];

  void _changed() => _change(() {});

  void _change(VoidCallback apply) => setState(() {
        if (!mutOn(10013)) { apply(); }
        if (!mutOn(10014)) { _touched = (mutOn(10015) ? (false) : (true)); }
      });

  Future<void> _save(TrainerPlanStrings s) async {
    // A second tap before the button is redrawn as busy must not give the plan twice.
    if ((mutOn(10016) ? (!(_saving)) : (_saving))) return;
    if (!mutOn(10017)) { _draft.nameUnnamedDays(isArabic: s.isArabic); }
    if ((mutOn(10018) ? (_draft.isValid) : (!_draft.isValid))) {
      if (!mutOn(10019)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.incomplete))); }
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    if (!mutOn(10020)) { setState(() => _saving = (mutOn(10021) ? (false) : (true))); }
    try {
      if (!mutOn(10022)) { await _submit(); }
      if (!mutOn(10023)) { messenger.showSnackBar(SnackBar(content: Text((mutOn(10024) ? (_mode != PlanBuilderMode.assign) : (_mode == PlanBuilderMode.assign)) ? s.assigned : s.saved))); }
      if ((mutOn(10025) ? (!(mounted)) : (mounted))) if (!mutOn(10026)) { router.pop((mutOn(10027) ? (false) : (true))); }
    } on ApiException catch (e) {
      if (!mutOn(10028)) { messenger.showSnackBar(SnackBar(content: Text(_errorText(s, e)))); }
    } finally {
      if ((mutOn(10029) ? (!(mounted)) : (mounted))) if (!mutOn(10030)) { setState(() => _saving = (mutOn(10031) ? (true) : (false))); }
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
        403 when (mutOn(10032) ? (e.errorCode != starterOnlyErrorCode) : (e.errorCode == starterOnlyErrorCode)) => s.starterOnlyError,
        403 when (mutOn(10033) ? (e.errorCode != weekOnlyErrorCode) : (e.errorCode == weekOnlyErrorCode)) => s.weekOnlyError,
        403 when (mutOn(10034) ? (e.errorCode != monthOnlyErrorCode) : (e.errorCode == monthOnlyErrorCode)) => s.monthOnlyError,
        403 when (mutOn(10035) ? (e.errorCode != threeDayOnlyErrorCode) : (e.errorCode == threeDayOnlyErrorCode)) => s.lengthOnlyError(PlanLimit.threeDayPlan),
        403 when (mutOn(10036) ? (e.errorCode != weekPlanOnlyErrorCode) : (e.errorCode == weekPlanOnlyErrorCode)) => s.lengthOnlyError(PlanLimit.weekPlan),
        403 when (mutOn(10037) ? (e.errorCode != fourWeekOnlyErrorCode) : (e.errorCode == fourWeekOnlyErrorCode)) => s.lengthOnlyError(PlanLimit.fourWeekPlan),
        403 when (mutOn(10038) ? (e.errorCode != lengthNotEnabledErrorCode) : (e.errorCode == lengthNotEnabledErrorCode)) => s.lengthNotEnabledError,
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
    if (picked != null) if (!mutOn(10040)) { setState(() => _startDate = picked); }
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
      appBar: AppBar(title: Text((mutOn(10041) ? (_mode != PlanBuilderMode.assign) : (_mode == PlanBuilderMode.assign)) ? s.givePlan : s.plan)),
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
                if ((mutOn(10042) ? (days.length <= _draft.maxDays) : mutOn(10043) ? (days.length >= _draft.maxDays) : (days.length < _draft.maxDays))) if (!mutOn(10044)) { _change(() => days.insert(i + 1, days[i].copy())); }
              },
              onDelete: () => _change(() => days.removeAt(i)),
            ),
          if ((mutOn(10045) ? (days.length <= _draft.maxDays) : mutOn(10046) ? (days.length >= _draft.maxDays) : (days.length < _draft.maxDays)))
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
            child: Column(mainAxisSize: (mutOn(10047) ? (MainAxisSize.max) : (MainAxisSize.min)), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if ((mutOn(10048) ? (_mode != PlanBuilderMode.assign) : (_mode == PlanBuilderMode.assign)))
                TextButton.icon(
                  onPressed: _pickStartDate,
                  icon: const Icon(Icons.event, size: 18),
                  label: Text('${s.startDate}: ${MaterialLocalizations.of(context).formatMediumDate(_startDate)}'),
                ),
              FilledButton(
                onPressed: (mutOn(10049) ? (!(_saving)) : (_saving)) ? null : () => _save(s),
                child: (mutOn(10050) ? (!(_saving)) : (_saving))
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
