import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';
import '../../../core/unsaved_guard.dart';
import '../data/plan_api.dart';
import '../data/plan_draft.dart';
import '../data/plan_draft_box.dart';
import 'plan_builder_header.dart';
import 'plan_day_card.dart';
import 'trainer_plan_strings.dart';
import 'unfinished_plan.dart';

enum PlanBuilderMode { assign, editPlan, newTemplate, editTemplate }

/// What the builder opens with and what its main button does.
class PlanBuilderArgs {
  final PlanBuilderMode mode;
  final PlanDraft draft;
  final String? clientId;
  final TrainingPlanSummaryModel? plan;
  final String? templateId;

  const PlanBuilderArgs({required this.mode, required this.draft, this.clientId, this.plan, this.templateId});

  /// What is being written, for keeping it on the phone. An edit names the version it started
  /// from: once the plan changed, an old edit of it is no longer offered.
  String get draftKey => switch (mode) {
        PlanBuilderMode.assign => 'client:$clientId',
        PlanBuilderMode.editPlan => 'plan:${plan?.id}:${plan?.version}',
        PlanBuilderMode.newTemplate => 'template:new',
        PlanBuilderMode.editTemplate => 'template:$templateId',
      };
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
  late PlanDraft _draft = widget.args.draft;
  late String? _templateId = widget.args.templateId;
  late final UnfinishedPlanKeeper _keeper = UnfinishedPlanKeeper(
    box: PlanDraftBox(coachId: ref.read(authProvider).user?.id ?? '', key: widget.args.draftKey),
    current: () => UnfinishedPlan(draft: _draft, startDate: _startDate, templateId: _templateId),
  );
  DateTime _startDate = DateUtils.dateOnly(DateTime.now());
  int _week = 0;
  bool _saving = false;

  /// The coach changed something that is not saved yet.
  bool _touched = false;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  PlanBuilderMode get _mode => widget.args.mode;

  List<DayDraft> get _days => _draft.weeks[_draft.sameEveryWeek ? 0 : _week.clamp(0, _draft.weeks.length - 1)];

  @override
  void initState() {
    super.initState();
    final left = _keeper.box.read();
    if (left != null) WidgetsBinding.instance.addPostFrameCallback((_) => _offer(left));
  }

  @override
  void dispose() {
    _keeper.dispose();
    super.dispose();
  }

  /// The app was closed over a plan for this client (or this template): carry on with it?
  Future<void> _offer(UnfinishedPlan left) async {
    if (!mounted) return;
    final carryOn = await askUnfinishedPlan(context, left, isArabic: _isArabic);
    if (!mounted) return;
    if (!carryOn) return _keeper.forget();
    setState(() {
      _draft = left.draft;
      _templateId = left.templateId;
      _startDate = _notPast(left.startDate);
      _week = 0;
      _touched = true;
    });
  }

  /// A start day that has gone by since is today.
  DateTime _notPast(DateTime? day) => day != null && day.isAfter(_startDate) ? day : _startDate;

  void _changed() => _change(() {});

  void _change(VoidCallback apply) {
    setState(() {
      apply();
      _touched = true;
    });
    _keeper.changed();
  }

  Future<void> _save(TrainerPlanStrings s) async {
    // A second tap before the button is redrawn as busy must not give the plan twice.
    if (_saving) return;
    _draft.nameUnnamedDays(isArabic: s.isArabic);
    if (!_draft.isValid) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.incomplete)));
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() => _saving = true);
    try {
      await _submit();
      _keeper.forget();
      messenger.showSnackBar(SnackBar(content: Text(_mode == PlanBuilderMode.assign ? s.assigned : s.saved)));
      if (mounted) router.pop(true);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_errorText(s, e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _submit() {
    final api = ref.read(planApiProvider);
    final a = widget.args;
    return switch (_mode) {
      PlanBuilderMode.assign =>
        api.assign(clientId: a.clientId!, draft: _draft, startDate: _startDate, templateId: _templateId),
      PlanBuilderMode.editPlan => api.update(plan: a.plan!, draft: _draft),
      PlanBuilderMode.newTemplate || PlanBuilderMode.editTemplate => api.saveTemplate(templateId: a.templateId, draft: _draft),
    };
  }

  static String _errorText(TrainerPlanStrings s, ApiException e) => switch (e.statusCode) {
        409 => s.conflict,
        403 when e.errorCode == starterOnlyErrorCode => s.starterOnlyError,
        403 when e.errorCode == weekOnlyErrorCode => s.weekOnlyError,
        403 when e.errorCode == monthOnlyErrorCode => s.monthOnlyError,
        403 when e.errorCode == threeDayOnlyErrorCode => s.lengthOnlyError(PlanLimit.threeDayPlan),
        403 when e.errorCode == weekPlanOnlyErrorCode => s.lengthOnlyError(PlanLimit.weekPlan),
        403 when e.errorCode == fourWeekOnlyErrorCode => s.lengthOnlyError(PlanLimit.fourWeekPlan),
        403 when e.errorCode == lengthNotEnabledErrorCode => s.lengthNotEnabledError,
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
    if (picked != null) _change(() => _startDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainerPlanStrings(_isArabic);
    return UnsavedGuard(
      hasUnsaved: _touched,
      isArabic: _isArabic,
      body: s.unsaved,
      onLeave: _keeper.forget,
      child: _page(context, s),
    );
  }

  Widget _page(BuildContext context, TrainerPlanStrings s) {
    final days = _days;
    return RtlScaffold(
      isArabic: _isArabic,
      appBar: AppBar(title: Text(_mode == PlanBuilderMode.assign ? s.givePlan : s.plan)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          PlanBuilderHeader(key: ObjectKey(_draft), draft: _draft, strings: s, week: _week, onWeek: (w) => setState(() => _week = w), onChanged: _changed),
          const SizedBox(height: 12),
          for (var i = 0; i < days.length; i++)
            PlanDayCard(
              key: ObjectKey(days[i]),
              day: days[i],
              index: i,
              strings: s,
              onChanged: _changed,
              onDuplicate: () {
                if (days.length < _draft.maxDays) _change(() => days.insert(i + 1, days[i].copy()));
              },
              onDelete: () => _change(() => days.removeAt(i)),
            ),
          if (days.length < _draft.maxDays)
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
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_mode == PlanBuilderMode.assign)
                TextButton.icon(
                  onPressed: _pickStartDate,
                  icon: const Icon(Icons.event, size: 18),
                  label: Text('${s.startDate}: ${MaterialLocalizations.of(context).formatMediumDate(_startDate)}'),
                ),
              FilledButton(
                onPressed: _saving ? null : () => _save(s),
                child: _saving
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
