import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../progress_journey/progress_journey_model.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/rtl_scaffold.dart';
import '../coach_board_strings.dart';
import '../exercise_insights.dart';
import '../exercise_progress_model.dart';
import '../exercise_progress_strings.dart';
import '../progress_stats.dart';
import '../progress_strings.dart';
import '../session_insights.dart';
import '../session_strings.dart';
import 'board_insight_card.dart';
import 'exercise_card.dart';
import 'progress_cards.dart';
import 'progress_hero.dart';
import 'session_feed.dart';
import 'session_recap_view.dart';
import 'next_session_plan_card.dart';

/// How the board is read: session by session (default) or exercise by exercise.
enum ExerciseBoardTab { sessions, exercises }

/// pt.exercise_progress — "My Progress": the month on a navy hero (sessions, kilos, streak, time),
/// the goal story, a consistency heatmap, the month's records and muscle balance, then either the
/// month's sessions by week or day tabs with one card per exercise.
/// Shared by the trainee app (own board) and the trainer app (a client's, [audience] = coach).
class ExerciseProgressView extends StatefulWidget {
  final ExerciseProgressModel board;
  final ProgressGoalType? goal;
  final bool isArabic;
  final ProgressAudience audience;

  /// Shown above everything, e.g. the trainee's "keep training" card once the trial is over.
  final Widget? header;

  /// Shown between the month's highlights and the session list, e.g. the member's "renew" card.
  final Widget? cta;

  /// Shown under the cards, e.g. the trainee's "keep tracking" line during the trial.
  final Widget? footer;

  /// Replaces the empty-board message, e.g. the member's "what happens at your first session".
  final Widget? empty;

  /// Empty-state text when no [empty] widget is given; defaults to the trainee wording.
  final String? emptyBody;

  final ExerciseBoardTab initialTab;

  /// Opens a session's recap; defaults to a page with [SessionRecapView].
  final ValueChanged<String>? onOpenSession;

  /// "Today", for the streak and the "This week" heading; injectable for tests.
  final DateTime? now;

  const ExerciseProgressView({
    super.key,
    required this.board,
    required this.goal,
    required this.isArabic,
    this.audience = ProgressAudience.member,
    this.header,
    this.cta,
    this.footer,
    this.empty,
    this.emptyBody,
    this.initialTab = ExerciseBoardTab.sessions,
    this.onOpenSession,
    this.now,
  });

  @override
  State<ExerciseProgressView> createState() => _ExerciseProgressViewState();
}

class _ExerciseProgressViewState extends State<ExerciseProgressView> {
  late ExerciseBoardTab _tab = widget.initialTab;
  late ProgressMonth _month = _latestMonth;
  TrainingDayModel? _day;

  DateTime get _now => widget.now ?? DateTime.now();

  /// The month of the latest session (so a quiet month never opens on zeros), else this month.
  /// The coach reads about the client, the member about themselves.
  ExerciseProgressStrings get _strings => (mutOn(814) ? (widget.audience != ProgressAudience.coach) : (widget.audience == ProgressAudience.coach))
      ? CoachBoardStrings(widget.isArabic)
      : ExerciseProgressStrings(widget.isArabic);

  ProgressMonth get _latestMonth => ProgressMonth.of(widget.board.latestSession?.date ?? _now);

  ProgressMonth get _firstMonth => ProgressMonth.of((mutOn(815) ? (widget.board.sessions.lastOrNull) : (widget.board.sessions.firstOrNull))?.date ?? _now);

  @override
  void didUpdateWidget(covariant ExerciseProgressView old) {
    super.didUpdateWidget(old);
    if ((mutOn(816) ? (old.board.sessions.length == widget.board.sessions.length) : (old.board.sessions.length != widget.board.sessions.length))) if (!mutOn(817)) { _month = _latestMonth; }
  }

  @override
  Widget build(BuildContext context) {
    final strings = _strings;
    final board = widget.board;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.header != null) widget.header!,
        if ((mutOn(819) ? (!(board.isEmpty)) : (board.isEmpty)))
          widget.empty ?? EmptyState(icon: Icons.fitness_center, title: strings.emptyTitle, subtitle: widget.emptyBody ?? strings.emptyBody)
        else
          ..._board(board, strings),
        if (widget.footer != null) widget.footer!,
      ],
    );
  }

  List<Widget> _board(ExerciseProgressModel board, ExerciseProgressStrings strings) {
    final records = PersonalRecord.inMonth(board, _month);
    final muscles = MuscleBalance.of(board, _month);
    return [
      ProgressHero(
        recap: MonthlyRecap.of(board, _month),
        streak: WeeklyStreak.of(board, _now),
        strings: strings,
        audience: widget.audience,
        onPrevious: (mutOn(822) ? (!(_month.isAfter(_firstMonth))) : (_month.isAfter(_firstMonth))) ? () => setState(() => _month = _month.previous) : null,
        onNext: (mutOn(824) ? (!(ProgressMonth.of(_now).isAfter(_month))) : (ProgressMonth.of(_now).isAfter(_month))) ? () => setState(() => _month = _month.next) : null,
      ),
      const SizedBox(height: 12),
      BoardInsightCard(board: board, goal: widget.goal, strings: strings),
      const SizedBox(height: 12),
      ConsistencyHeatmap(heatmap: HeatmapMonth.of(board, _month, firstWeekday: strings.firstWeekday), strings: strings),
      if ((mutOn(826) ? (!(records.isNotEmpty)) : mutOn(827) ? (records.isEmpty) : (records.isNotEmpty))) ...[const SizedBox(height: 16), PersonalRecordWall(records: records, strings: strings)],
      if ((mutOn(828) ? (!(muscles.isMeaningful)) : (muscles.isMeaningful))) ...[
        const SizedBox(height: 16),
        MuscleBalanceCard(balance: muscles, strings: strings, audience: widget.audience),
      ],
      if (widget.cta != null) ...[const SizedBox(height: 16), widget.cta!],
      const SizedBox(height: 16),
      _TabSwitch(tab: _tab, strings: strings, onChanged: (tab) => setState(() => _tab = tab)),
      const SizedBox(height: 12),
      if ((mutOn(830) ? (_tab != ExerciseBoardTab.sessions) : (_tab == ExerciseBoardTab.sessions))) ..._sessions(board, strings) else ..._exercises(board, strings),
    ];
  }

  List<Widget> _sessions(ExerciseProgressModel board, ExerciseProgressStrings strings) {
    final plan = NextSessionPlan.of(board);
    return [
      if (plan != null) NextSessionPlanCard(plan: plan, summary: board.summary, strings: strings),
      SessionFeed(board: board, month: _month, strings: strings, onOpenSession: _open, now: _now),
    ];
  }

  void _open(String sessionId) {
    final open = widget.onOpenSession;
    if (open != null) return open(sessionId);
    final session = (mutOn(833) ? (widget.board.sessions.where((s) => s.sessionId == sessionId).lastOrNull) : (widget.board.sessions.where((s) => (mutOn(834) ? (s.sessionId != sessionId) : (s.sessionId == sessionId))).firstOrNull));
    if (session == null) return;
    final strings = _strings;
    if (!mutOn(836)) { Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => RtlScaffold(
        isArabic: widget.isArabic,
        appBar: AppBar(title: Text(strings.sessionDetails)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [SessionRecapView(board: widget.board, session: session, strings: strings)],
        ),
      ),
    )); }
  }

  List<Widget> _exercises(ExerciseProgressModel board, ExerciseProgressStrings strings) {
    final lead = ExerciseLead.forGoal(widget.goal);
    return [
      if ((mutOn(837) ? (board.days.length >= 1) : mutOn(838) ? (board.days.length <= 1) : (board.days.length > 1))) _DayChips(days: board.days, selected: _day, strings: strings, onSelected: _select),
      const SizedBox(height: 8),
      for (final exercise in board.exercisesFor(_day)) ExerciseCard(exercise: exercise, lead: lead, strings: strings),
    ];
  }

  void _select(TrainingDayModel? day) => setState(() => _day = day);
}

class _TabSwitch extends StatelessWidget {
  final ExerciseBoardTab tab;
  final ExerciseProgressStrings strings;
  final ValueChanged<ExerciseBoardTab> onChanged;

  const _TabSwitch({required this.tab, required this.strings, required this.onChanged});

  @override
  Widget build(BuildContext context) => SegmentedButton<ExerciseBoardTab>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: ExerciseBoardTab.sessions,
            icon: const Icon(Icons.event_note_outlined),
            label: Text(strings.tabSessions),
          ),
          ButtonSegment(
            value: ExerciseBoardTab.exercises,
            icon: const Icon(Icons.fitness_center),
            label: Text(strings.tabExercises),
          ),
        ],
        selected: {tab},
        onSelectionChanged: (selection) => onChanged((mutOn(839) ? (selection.last) : (selection.first))),
      );
}

class _DayChips extends StatelessWidget {
  final List<TrainingDayModel> days;
  final TrainingDayModel? selected;
  final ExerciseProgressStrings strings;
  final ValueChanged<TrainingDayModel?> onSelected;

  const _DayChips({required this.days, required this.selected, required this.strings, required this.onSelected});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _chip(strings.allDays, selected == null, () => onSelected(null)),
            for (final day in days)
              _chip('${strings.dayLabel(day.label)} · ${day.sessionsCount}', identical(selected, day), () => onSelected(day)),
          ],
        ),
      );

  Widget _chip(String label, bool isSelected, VoidCallback onTap) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: ChoiceChip(label: Text(label), selected: isSelected, onSelected: (_) => onTap()),
      );
}
