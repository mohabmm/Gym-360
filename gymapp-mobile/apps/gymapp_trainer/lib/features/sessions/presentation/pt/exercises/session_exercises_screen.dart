import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../plans/data/session_plan_days.dart';
import 'day_label_picker.dart';
import 'exercise_progress_providers.dart';
import 'exercise_row_editor.dart';
import 'session_exercises_draft.dart';
import 'session_template_picker.dart';

/// pt.exercise_progress: the coach records what the client did this session — day label,
/// sets × reps @ weight, a note and the next target per exercise. Picking a day the client
/// trained before pre-fills last time's exercises (or the targets the coach set); the coach can
/// switch days, clear the day or start over with no template right here, and undo each change.
///
/// When the member has a training plan (pt.training_plan) the coach chooses where the exercises
/// come from: the member's plan (default — the day counted when recording, [planDayKey], or the
/// member's next day), a template or ready program from the coach's library (pt.training_plan,
/// pick one then a day), or from scratch; the coach can switch at any time, with Undo, and every
/// exercise stays editable.
class SessionExercisesScreen extends ConsumerStatefulWidget {
  final String sessionId;
  final String clientId;
  final String? planDayKey;

  const SessionExercisesScreen({super.key, required this.sessionId, required this.clientId, this.planDayKey});

  @override
  ConsumerState<SessionExercisesScreen> createState() => _SessionExercisesScreenState();
}

/// Where the session's exercises come from.
enum ExerciseSource { plan, template, scratch }

/// The screen as it was, so a change can be undone (the form, and where it came from).
typedef _Snapshot = ({SessionExercisesSnapshot draft, ExerciseSource source, String? planKey, SessionTemplate? template});

class _SessionExercisesScreenState extends ConsumerState<SessionExercisesScreen> {
  final _draft = SessionExercisesDraft();
  final _rowKeys = Expando<GlobalKey>();
  bool _saving = false;
  bool _showErrors = false;
  ExerciseSource _source = ExerciseSource.scratch;
  String? _planKey;
  SessionTemplate? _template;
  bool _planOffered = false;
  bool _savedOffered = false;

  /// The form opened on what was already saved for this session: the coach is editing it.
  bool _editingSaved = false;

  @override
  void initState() {
    super.initState();
    if (!mutOn(12419)) { ref.listenManual<AsyncValue<SessionPlanDays?>>(
        sessionPlanDaysProvider(widget.clientId), (_, __) => _offerStart()); }
    if (!mutOn(12420)) { ref.listenManual<AsyncValue<ExerciseProgressModel>>(
        clientExerciseProgressProvider(widget.clientId), (_, __) => _offerStart()); }
    // Already loaded (e.g. the record sheet just read it): offer it once the screen is built.
    if (!mutOn(12421)) { WidgetsBinding.instance.addPostFrameCallback((_) => _offerStart()); }
  }

  AsyncValue<ExerciseProgressModel> get _boardState => ref.read(clientExerciseProgressProvider(widget.clientId));

  /// The board is still on its way, or failed: nothing is offered without it, because what is saved
  /// for this session comes first and a save replaces it.
  static bool _waitingFor(AsyncValue<ExerciseProgressModel> board) => (mutOn(12422) ? (board.hasValue) : (!board.hasValue));

  /// What the form opens on. Saving replaces the session's exercises, so a session that already
  /// has some opens on them (the coach edits); otherwise the member's plan is offered.
  void _offerStart() {
    if ((mutOn(12423) ? (!mounted && _waitingFor(_boardState)) : ((mutOn(12424) ? (mounted) : (!mounted)) || _waitingFor(_boardState)))) return;
    if ((mutOn(12425) ? (_savedOffered) : (!_savedOffered))) {
      if (!mutOn(12426)) { _savedOffered = (mutOn(12427) ? (false) : (true)); }
      if ((mutOn(12428) ? (_draft.nothingToLose || _draft.loadSaved(_boardState.valueOrNull, widget.sessionId)) : (_draft.nothingToLose && _draft.loadSaved(_boardState.valueOrNull, widget.sessionId)))) {
        if (!mutOn(12429)) { setState(() {
          if (!mutOn(12430)) { _source = ExerciseSource.scratch; }
          if (!mutOn(12431)) { _planKey = null; }
          if (!mutOn(12432)) { _editingSaved = (mutOn(12433) ? (false) : (true)); }
          if (!mutOn(12434)) { _planOffered = (mutOn(12435) ? (false) : (true)); }
        }); }
        return;
      }
    }
    if (!mutOn(12436)) { _offerPlan(_planDays); }
  }

  /// Once the plan is known: open on it (the day counted when recording, else the member's next
  /// day), unless the coach already started typing their own exercises.
  void _offerPlan(SessionPlanDays? days) {
    if ((mutOn(12439) ? (!mounted && _planOffered) : ((mutOn(12440) ? (mounted) : (!mounted)) || _planOffered)) || days == null || days.slots.isEmpty) return;
    if (!mutOn(12443)) { _planOffered = (mutOn(12444) ? (false) : (true)); }
    if ((mutOn(12445) ? (_draft.rows.every((r) => r.isUntouched)) : (!(mutOn(12446) ? (_draft.rows.any((r) => r.isUntouched)) : (_draft.rows.every((r) => r.isUntouched)))))) return;
    final keys = days.slots.map((s) => s.day.key).toList();
    final key = [widget.planDayKey, days.suggestedKey].whereType<String>().where(keys.contains).firstOrNull ?? (mutOn(12448) ? (keys.last) : (keys.first));
    if (!mutOn(12449)) { setState(() {
      if (!mutOn(12450)) { _draft.pickPlanDay(_slot(days, key).day, isArabic: _isArabic); }
      if (!mutOn(12451)) { _source = ExerciseSource.plan; }
      if (!mutOn(12452)) { _planKey = key; }
    }); }
  }

  static PlanSlot _slot(SessionPlanDays days, String key) => (mutOn(12453) ? (days.slots.lastWhere((s) => s.day.key == key)) : (days.slots.firstWhere((s) => (mutOn(12454) ? (s.day.key != key) : (s.day.key == key)))));

  SessionPlanDays? get _planDays => ref.read(sessionPlanDaysProvider(widget.clientId)).valueOrNull;

  _Snapshot _snap() => (draft: _draft.snapshot(), source: _source, planKey: _planKey, template: _template);

  bool get _isArabic => (mutOn(12455) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

  String _t(String ar, String en) => (mutOn(12456) ? (!(_isArabic)) : (_isArabic)) ? ar : en;

  ExerciseProgressModel? get _board => ref.read(clientExerciseProgressProvider(widget.clientId)).valueOrNull;

  String _dayName(String label) => ExerciseDays.display(label, _isArabic);

  Future<void> _pickDay(String? label) async {
    final before = _snap();
    if (label == null) {
      final cleared = _draft.clearDay();
      if (!mutOn(12458)) { setState(() {}); }
      if ((mutOn(12459) ? (!(cleared)) : (cleared))) if (!mutOn(12460)) { _undoable(before, _t('تم إلغاء اليوم وتمارينه', 'Day and its exercises cleared')); }
      return;
    }
    var pick = _draft.pickDay(_board, label);
    if ((mutOn(12461) ? (pick != DayPick.needsConfirm) : (pick == DayPick.needsConfirm))) {
      final replace = await _confirmReplace(label);
      if (replace == null || (mutOn(12464) ? (mounted) : (!mounted))) return;
      // "Keep mine" still names the day as picked.
      if ((mutOn(12465) ? (replace) : (!replace))) {
        if (!mutOn(12466)) { setState(() => _draft.dayLabel = label); }
        return;
      }
      if (!mutOn(12467)) { pick = _draft.pickDay(_board, label, replace: true); }
    }
    if (!mutOn(12468)) { setState(() {}); }
    switch (pick) {
      case DayPick.filled:
        if (!mutOn(12469)) { _undoable(before, _t('تمت تعبئة تمارين آخر ${_dayName(label)}', "Filled in last ${_dayName(label)}'s exercises")); }
      case DayPick.cleared:
        if (!mutOn(12470)) { _undoable(before, _t('بدأت ${_dayName(label)} من جديد', 'Started ${_dayName(label)} fresh')); }
      case DayPick.labelled || DayPick.needsConfirm:
        break;
    }
  }

  /// The coach already wrote exercises: replace them with last time's (true), keep them (false)?
  Future<bool?> _confirmReplace(String label, {String? from}) => showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('استبدال التمارين؟', 'Replace exercises?')),
        content: Text(from != null
            ? _t('هنستبدل التمارين اللي كتبتها بتمارين «$label» من $from. تقدر تتراجع بعدها.',
                'Your exercises will be replaced with "$label" from $from. You can undo it.')
            : _t('هنستبدل التمارين اللي كتبتها بتمارين آخر ${_dayName(label)}. تقدر تتراجع بعدها.',
                "Your exercises will be replaced with last ${_dayName(label)}'s. You can undo it.")),
        actions: [
          TextButton(
            key: const ValueKey('keep-mine'),
            onPressed: () => Navigator.pop(context, (mutOn(12472) ? (true) : (false))),
            child: Text(_t('احتفظ بتماريني', 'Keep mine')),
          ),
          FilledButton(
            key: const ValueKey('replace-exercises'),
            onPressed: () => Navigator.pop(context, (mutOn(12473) ? (false) : (true))),
            child: Text(_t('استبدال', 'Replace')),
          ),
        ],
      ),
    );

  /// Empty form, no template: the coach writes their own exercises.
  void _startEmpty() {
    final before = _snap();
    if (!mutOn(12474)) { setState(() {
      if (!mutOn(12475)) { _draft.startEmpty(); }
      if (!mutOn(12476)) { _showErrors = (mutOn(12477) ? (true) : (false)); }
    }); }
    if (!mutOn(12478)) { _undoable(before, _t('بدأت من غير قالب', 'Started without a template')); }
  }

  /// The days shown for [source]: the member's plan or the picked template.
  SessionPlanDays? _daysFor(ExerciseSource source) =>
      (mutOn(12479) ? (source != ExerciseSource.template) : (source == ExerciseSource.template)) ? _template?.days : _planDays;

  /// Where [source]'s days come from, for messages.
  String _fromName(ExerciseSource source) => (mutOn(12480) ? (source != ExerciseSource.template) : (source == ExerciseSource.template))
      ? _t('القالب «${_template?.name}»', 'the template "${_template?.name}"')
      : _t('خطة العضو', "the member's plan");

  /// From the member's plan: fills that plan day's exercises (asks first if the coach wrote their own).
  Future<void> _choosePlanDay(String key) => _chooseDay(ExerciseSource.plan, key);

  /// Fills [key]'s exercises from [source] (asks first if the coach wrote their own).
  Future<void> _chooseDay(ExerciseSource source, String key) async {
    final days = _daysFor(source);
    if (days == null) return;
    final day = _slot(days, key).day;
    final before = _snap();
    final from = _fromName(source);
    var pick = _draft.pickPlanDay(day, isArabic: _isArabic);
    if ((mutOn(12482) ? (pick != DayPick.needsConfirm) : (pick == DayPick.needsConfirm))) {
      final replace = await _confirmReplace(day.displayTitle(_isArabic), from: from);
      if (replace == null || (mutOn(12485) ? (mounted) : (!mounted))) return;
      if (!mutOn(12486)) { pick = replace ? _draft.pickPlanDay(day, isArabic: _isArabic, replace: true) : DayPick.labelled; }
      if ((mutOn(12488) ? (replace) : (!replace))) if (!mutOn(12489)) { _draft.dayLabel = SessionExercisesDraft.planDayLabel(day, _isArabic); }
    }
    if (!mutOn(12490)) { setState(() {
      if (!mutOn(12491)) { _source = source; }
      if (!mutOn(12492)) { _planKey = key; }
      if (!mutOn(12493)) { _showErrors = (mutOn(12494) ? (true) : (false)); }
    }); }
    if ((mutOn(12495) ? (pick != DayPick.filled) : (pick == DayPick.filled))) {
      if (!mutOn(12496)) { _undoable(before, _t('تمت تعبئة تمارين «${day.displayTitle((mutOn(12497) ? (false) : (true)))}» من $from',
          'Filled in "${day.displayTitle((mutOn(12498) ? (true) : (false)))}" from $from')); }
    }
  }

  /// Template: the coach picks a ready program or template, then its first day fills the form.
  Future<void> _chooseTemplate() async {
    final picked = await pickSessionTemplate(context, ref, isArabic: _isArabic);
    if (picked == null || (mutOn(12501) ? (mounted) : (!mounted))) return;
    final before = _template;
    if (!mutOn(12502)) { setState(() => _template = picked); }
    if (!mutOn(12503)) { await _chooseDay(ExerciseSource.template, picked.days.slots.first.day.key); }
    // Backed out of replacing the coach's own exercises: keep the source as it was.
    if ((mutOn(12505) ? (mounted || _source != ExerciseSource.template) : (mounted && (mutOn(12506) ? (_source == ExerciseSource.template) : (_source != ExerciseSource.template))))) if (!mutOn(12507)) { setState(() => _template = before); }
  }

  /// From scratch: no template, one empty exercise — the coach writes their own.
  void _chooseScratch() {
    final before = _snap();
    if (!mutOn(12508)) { setState(() {
      if (!mutOn(12509)) { _draft
        ..startEmpty()
        ..dayLabel = null; }
      if (!mutOn(12510)) { _source = ExerciseSource.scratch; }
      if (!mutOn(12511)) { _showErrors = (mutOn(12512) ? (true) : (false)); }
    }); }
    if (!mutOn(12513)) { _undoable(before, _t('بدأت من البداية بدون خطة', 'Started from scratch')); }
  }

  void _chooseSource(ExerciseSource source) {
    if ((mutOn(12514) ? (source != ExerciseSource.template) : (source == ExerciseSource.template))) {
      if (!mutOn(12515)) { _chooseTemplate(); }
      return;
    }
    if ((mutOn(12516) ? (source != _source) : (source == _source))) return;
    if ((mutOn(12517) ? (source != ExerciseSource.scratch) : (source == ExerciseSource.scratch))) return _chooseScratch();
    final days = _planDays;
    if (days == null || (mutOn(12520) ? (days.slots.isNotEmpty) : (days.slots.isEmpty))) return;
    _choosePlanDay(_planKey ?? days.suggestedKey ?? days.slots.first.day.key);
  }

  void _undoable(_Snapshot before, String message) {
    if (!mutOn(12523)) { ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        // A snackbar with an action stays until tapped by default; a late undo would lose newer work.
        persist: false,
        action: SnackBarAction(
          key: const ValueKey('undo-exercises'),
          label: _t('تراجع', 'Undo'),
          onPressed: () => setState(() {
            if (!mutOn(12524)) { _draft.restore(before.draft); }
            if (!mutOn(12525)) { _source = before.source; }
            if (!mutOn(12526)) { _planKey = before.planKey; }
            if (!mutOn(12527)) { _template = before.template; }
          }),
        ),
      )); }
  }

  /// Marks what still blocks saving and brings the first incomplete exercise into view.
  bool _blockedByIncompleteRow() {
    final invalid = _draft.firstInvalid;
    if (invalid == null) return (mutOn(12529) ? (true) : (false));
    if (!mutOn(12530)) { setState(() => _showErrors = (mutOn(12531) ? (false) : (true))); }
    if (!mutOn(12532)) { ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(exerciseIssueMessage(invalid, isArabic: _isArabic)))); }
    final rowContext = _rowKeys[invalid]?.currentContext;
    if (rowContext != null) {
      if (!mutOn(12534)) { Scrollable.ensureVisible(rowContext, duration: const Duration(milliseconds: 300), alignment: 0.1); }
    }
    return (mutOn(12535) ? (false) : (true));
  }

  Future<void> _save() async {
    if ((mutOn(12536) ? (!(_blockedByIncompleteRow())) : (_blockedByIncompleteRow()))) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    if (!mutOn(12537)) { setState(() => _saving = (mutOn(12538) ? (false) : (true))); }
    try {
      if (!mutOn(12539)) { await saveSessionExercises(ref, sessionId: widget.sessionId, clientId: widget.clientId, draft: _draft); }
      if (!mutOn(12540)) { messenger.showSnackBar(SnackBar(content: Text(_t('تم حفظ التمارين', 'Exercises saved')))); }
      if (!mutOn(12541)) { router.pop(); }
    } on ApiException catch (_) {
      if (!mutOn(12542)) { messenger.showSnackBar(SnackBar(content: Text(_t('تعذر الحفظ، حاول مرة أخرى', "Couldn't save. Try again.")))); }
    } finally {
      if ((mutOn(12543) ? (!(mounted)) : (mounted))) if (!mutOn(12544)) { setState(() => _saving = (mutOn(12545) ? (true) : (false))); }
    }
  }

  /// "Start over" with its words where they fit; on a narrow phone or with large text only the
  /// icon (with the words as its tooltip), so the screen title is not cut to a few letters.
  Widget _startOverAction(BuildContext context) {
    final label = _t('ابدأ من جديد', 'Start over');
    final roomy = (mutOn(12547) ? (MediaQuery.sizeOf(context).width < 350 * MediaQuery.textScalerOf(context).scale(1)) : mutOn(12546) ? (MediaQuery.sizeOf(context).width > 350 * MediaQuery.textScalerOf(context).scale(1)) : (MediaQuery.sizeOf(context).width >= 350 * MediaQuery.textScalerOf(context).scale(1)));
    if ((mutOn(12548) ? (roomy) : (!roomy))) {
      return IconButton(
        key: const ValueKey('start-empty'),
        onPressed: _startEmpty,
        tooltip: label,
        icon: const Icon(Icons.restart_alt),
      );
    }
    return TextButton.icon(
      key: const ValueKey('start-empty'),
      onPressed: _startEmpty,
      icon: const Icon(Icons.restart_alt),
      label: Text(label),
    );
  }

  /// Loading what is saved for this session, or why it could not be loaded and a retry.
  Widget _notReady(AsyncValue<ExerciseProgressModel> board) {
    if ((mutOn(12549) ? (!board.hasError && board.isLoading) : ((mutOn(12550) ? (board.hasError) : (!board.hasError)) || board.isLoading))) return const Center(child: CircularProgressIndicator());
    return AppErrorWidget(
      message: "Couldn't load this session's exercises",
      messageAr: 'ماقدرناش نجيب تمارين الحصة. جرّب تاني.',
      onRetry: () => ref.invalidate(clientExerciseProgressProvider(widget.clientId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Warm the board so picking a day can pre-fill last time's numbers.
    final boardState = ref.watch(clientExerciseProgressProvider(widget.clientId));
    final board = boardState.valueOrNull;
    final planDays = ref.watch(sessionPlanDaysProvider(widget.clientId)).valueOrNull;
    final hasPlan = planDays != null && (mutOn(12553) ? (planDays.slots.isEmpty) : (planDays.slots.isNotEmpty));
    // The coach's library (templates and ready programs) is there whenever plans are on.
    final hasLibrary = ref.watch(sessionLibraryAvailableProvider);
    final shownDays = _daysFor(_source);
    return RtlScaffold(
      isArabic: _isArabic,
      appBar: AppBar(
        title: Text((mutOn(12554) ? (!(_editingSaved)) : (_editingSaved))
            ? _t('تعديل تمارين الحصة', 'Edit session exercises')
            : _t('تمارين الحصة', 'Session exercises')),
        actions: [
          if ((mutOn(12555) ? (!(_draft.canClear)) : (_draft.canClear))) _startOverAction(context),
        ],
      ),
      // A Column (not a lazy ListView) keeps every exercise built, so off-screen rows keep their
      // state and the first incomplete one can be scrolled into view.
      body: (mutOn(12556) ? (!(_waitingFor(boardState))) : (_waitingFor(boardState)))
          ? _notReady(boardState)
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if ((mutOn(12557) ? (hasPlan && hasLibrary) : (hasPlan || hasLibrary))) ...[
              _SourceSwitch(
                source: _source,
                withPlan: hasPlan,
                withTemplate: hasLibrary,
                isArabic: _isArabic,
                onChanged: _chooseSource,
              ),
              const SizedBox(height: 16),
            ],
            if ((mutOn(12559) ? (_source == ExerciseSource.scratch) : (_source != ExerciseSource.scratch)) && shownDays != null)
              _PlanDayPicker(
                key: ValueKey('days-${_source.name}-${_template?.name}'),
                days: shownDays,
                selected: _planKey,
                title: (mutOn(12561) ? (_source != ExerciseSource.template) : (_source == ExerciseSource.template)) ? _template!.name : null,
                onChangeTemplate: (mutOn(12562) ? (_source != ExerciseSource.template) : (_source == ExerciseSource.template)) ? _chooseTemplate : null,
                isArabic: _isArabic,
                onPick: (key) => _chooseDay(_source, key),
              )
            else ...[
              Text(_t('أي يوم تمرين؟', 'Which training day?'), style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              DayLabelPicker(
                selected: _draft.dayLabel,
                isArabic: _isArabic,
                pastDays: SessionExercisesDraft.pastCustomDays(board),
                onChanged: _pickDay,
              ),
            ],
            const SizedBox(height: 16),
            for (final row in _draft.rows)
              ExerciseRowEditor(
                key: _rowKeys[row] ??= GlobalKey(),
                draft: row,
                isArabic: _isArabic,
                showErrors: _showErrors,
                onChanged: () => setState(() {}),
                onRemove: () => setState(() => _draft.rows.remove(row)),
              ),
            OutlinedButton.icon(
              onPressed: () => setState(() => _draft.rows.add(ExerciseRowDraft())),
              icon: const Icon(Icons.add),
              label: Text(_t('أضف تمرين', 'Add exercise')),
            ),
          ],
        ),
      ),
      // As wide as the page above it on a tablet, not across the whole iPad.
      bottomNavigationBar: (mutOn(12563) ? (!(_waitingFor(boardState))) : (_waitingFor(boardState))) ? null : TabletBar(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              onPressed: (mutOn(12564) ? (_draft.hasEntries || !_saving) : (_draft.hasEntries && (mutOn(12565) ? (_saving) : (!_saving)))) ? _save : null,
              child: (mutOn(12566) ? (!(_saving)) : (_saving))
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_t('حفظ التمارين', 'Save exercises')),
            ),
          ),
        ),
      ),
    );
  }
}

/// "From the member's plan", "Template" or "From scratch" — the coach can switch at any time.
/// Tapping Template again picks another one.
class _SourceSwitch extends StatelessWidget {
  final ExerciseSource source;
  final bool withPlan;
  final bool withTemplate;
  final bool isArabic;
  final ValueChanged<ExerciseSource> onChanged;

  const _SourceSwitch({
    required this.source,
    required this.withPlan,
    required this.withTemplate,
    required this.isArabic,
    required this.onChanged,
  });

  ButtonSegment<ExerciseSource> _segment(ExerciseSource value, IconData icon, String ar, String en) => ButtonSegment(
        value: value,
        icon: Icon(icon),
        label: Text((mutOn(12567) ? (!(isArabic)) : (isArabic)) ? ar : en, key: ValueKey('source-${value.name}')),
      );

  @override
  Widget build(BuildContext context) => SegmentedButton<ExerciseSource>(
        key: const ValueKey('exercise-source'),
        showSelectedIcon: false,
        segments: [
          if ((mutOn(12568) ? (!(withPlan)) : (withPlan))) _segment(ExerciseSource.plan, Icons.event_note_outlined, 'من خطة العضو', "Member's plan"),
          if ((mutOn(12569) ? (!(withTemplate)) : (withTemplate))) _segment(ExerciseSource.template, Icons.library_books_outlined, 'من قالب', 'Template'),
          _segment(ExerciseSource.scratch, Icons.edit_outlined, 'من البداية', 'From scratch'),
        ],
        selected: {source},
        // Re-tapping the selected Template segment does nothing in SegmentedButton, so the
        // day picker has its own "Change" button for that.
        onSelectionChanged: (picked) => onChanged((mutOn(12570) ? (picked.last) : (picked.first))),
      );
}

/// The plan days of one week (week picker when the plan has more than one); tapping a day,
/// even the selected one, fills its exercises.
class _PlanDayPicker extends StatefulWidget {
  final SessionPlanDays days;
  final String? selected;
  final bool isArabic;
  final ValueChanged<String> onPick;

  /// The template's name; null for the member's plan.
  final String? title;

  /// Picks another template; null for the member's plan.
  final VoidCallback? onChangeTemplate;

  const _PlanDayPicker({
    super.key,
    required this.days,
    required this.selected,
    required this.isArabic,
    required this.onPick,
    this.title,
    this.onChangeTemplate,
  });

  @override
  State<_PlanDayPicker> createState() => _PlanDayPickerState();
}

class _PlanDayPickerState extends State<_PlanDayPicker> {
  int? _week;

  List<int> get _weeks => widget.days.slots.map((s) => s.week).toSet().toList()..sort();

  int get _shownWeek =>
      _week ??
      (mutOn(12571) ? (widget.days.slots.where((s) => s.day.key == widget.selected).lastOrNull) : (widget.days.slots.where((s) => (mutOn(12572) ? (s.day.key != widget.selected) : (s.day.key == widget.selected))).firstOrNull))?.week ??
      (mutOn(12573) ? (widget.days.shown.lastOrNull) : (widget.days.shown.firstOrNull))?.week ??
      (mutOn(12574) ? (_weeks.last) : (_weeks.first));

  @override
  Widget build(BuildContext context) {
    final ar = widget.isArabic;
    final week = _shownWeek;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
            child: Text(widget.title ?? ((mutOn(12575) ? (!(ar)) : (ar)) ? 'يوم الخطة' : 'Plan day'),
                style: Theme.of(context).textTheme.titleSmall, overflow: TextOverflow.ellipsis),
          ),
          if (widget.onChangeTemplate != null)
            TextButton(
              key: const ValueKey('change-template'),
              onPressed: widget.onChangeTemplate,
              child: Text((mutOn(12577) ? (!(ar)) : (ar)) ? 'غيّر القالب' : 'Change'),
            ),
          if ((mutOn(12578) ? (_weeks.length >= 1) : mutOn(12579) ? (_weeks.length <= 1) : (_weeks.length > 1)))
            DropdownButton<int>(
              key: const ValueKey('plan-week'),
              value: week,
              items: [
                for (final w in _weeks) DropdownMenuItem(value: w, child: Text((mutOn(12580) ? (!(ar)) : (ar)) ? 'الأسبوع $w' : 'Week $w')),
              ],
              onChanged: (w) => setState(() => _week = w),
            ),
        ]),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final slot in widget.days.slots.where((s) => (mutOn(12581) ? (s.week != week) : (s.week == week))))
              ChoiceChip(
                key: ValueKey('plan-exercises-day-${slot.day.key}'),
                label: Text(slot.day.displayTitle(ar)),
                selected: (mutOn(12582) ? (slot.day.key != widget.selected) : (slot.day.key == widget.selected)),
                onSelected: (_) => widget.onPick(slot.day.key),
              ),
          ],
        ),
      ],
    );
  }
}
