import 'package:flutter/material.dart';

import '../../../../plans/data/session_plan_days.dart';

/// Where the session's exercises come from.
enum ExerciseSource { plan, template, scratch }

/// "From the member's plan", "Template" or "From scratch" — the coach can switch at any time.
/// Tapping Template again picks another one.
class SourceSwitch extends StatelessWidget {
  final ExerciseSource source;
  final bool withPlan;
  final bool withTemplate;
  final bool isArabic;
  final ValueChanged<ExerciseSource> onChanged;

  const SourceSwitch({
    super.key,
    required this.source,
    required this.withPlan,
    required this.withTemplate,
    required this.isArabic,
    required this.onChanged,
  });

  ButtonSegment<ExerciseSource> _segment(ExerciseSource value, IconData icon, String ar, String en) => ButtonSegment(
        value: value,
        icon: Icon(icon),
        label: Text(isArabic ? ar : en, key: ValueKey('source-${value.name}')),
      );

  @override
  Widget build(BuildContext context) => SegmentedButton<ExerciseSource>(
        key: const ValueKey('exercise-source'),
        showSelectedIcon: false,
        segments: [
          if (withPlan) _segment(ExerciseSource.plan, Icons.event_note_outlined, 'من خطة العضو', "Member's plan"),
          if (withTemplate) _segment(ExerciseSource.template, Icons.library_books_outlined, 'من قالب', 'Template'),
          _segment(ExerciseSource.scratch, Icons.edit_outlined, 'من البداية', 'From scratch'),
        ],
        selected: {source},
        // Re-tapping the selected Template segment does nothing in SegmentedButton, so the
        // day picker has its own "Change" button for that.
        onSelectionChanged: (picked) => onChanged(picked.first),
      );
}

/// The plan days of one week (week picker when the plan has more than one); tapping a day,
/// even the selected one, fills its exercises.
class PlanDayPicker extends StatefulWidget {
  final SessionPlanDays days;
  final String? selected;
  final bool isArabic;
  final ValueChanged<String> onPick;

  /// The template's name; null for the member's plan.
  final String? title;

  /// Picks another template; null for the member's plan.
  final VoidCallback? onChangeTemplate;

  const PlanDayPicker({
    super.key,
    required this.days,
    required this.selected,
    required this.isArabic,
    required this.onPick,
    this.title,
    this.onChangeTemplate,
  });

  @override
  State<PlanDayPicker> createState() => _PlanDayPickerState();
}

class _PlanDayPickerState extends State<PlanDayPicker> {
  int? _week;

  List<int> get _weeks => widget.days.slots.map((s) => s.week).toSet().toList()..sort();

  int get _shownWeek =>
      _week ??
      widget.days.slots.where((s) => s.day.key == widget.selected).firstOrNull?.week ??
      widget.days.shown.firstOrNull?.week ??
      _weeks.first;

  @override
  Widget build(BuildContext context) {
    final ar = widget.isArabic;
    final week = _shownWeek;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
            child: Text(widget.title ?? (ar ? 'يوم الخطة' : 'Plan day'),
                style: Theme.of(context).textTheme.titleSmall, overflow: TextOverflow.ellipsis),
          ),
          if (widget.onChangeTemplate != null)
            TextButton(
              key: const ValueKey('change-template'),
              onPressed: widget.onChangeTemplate,
              child: Text(ar ? 'غيّر القالب' : 'Change'),
            ),
          if (_weeks.length > 1)
            DropdownButton<int>(
              key: const ValueKey('plan-week'),
              value: week,
              items: [
                for (final w in _weeks) DropdownMenuItem(value: w, child: Text(ar ? 'الأسبوع $w' : 'Week $w')),
              ],
              onChanged: (w) => setState(() => _week = w),
            ),
        ]),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final slot in widget.days.slots.where((s) => s.week == week))
              ChoiceChip(
                key: ValueKey('plan-exercises-day-${slot.day.key}'),
                label: Text(slot.day.displayTitle(ar)),
                selected: slot.day.key == widget.selected,
                onSelected: (_) => widget.onPick(slot.day.key),
              ),
          ],
        ),
      ],
    );
  }
}
