import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../data/plan_draft.dart';
import 'plan_exercise_sheet.dart';
import 'trainer_plan_strings.dart';

/// One workout day in the builder: its name and exercises (drag to reorder, tap to edit).
class PlanDayCard extends StatelessWidget {
  final DayDraft day;
  final int index;
  final TrainerPlanStrings strings;
  final VoidCallback onChanged;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  const PlanDayCard({
    super.key,
    required this.day,
    required this.index,
    required this.strings,
    required this.onChanged,
    required this.onDuplicate,
    required this.onDelete,
  });

  Future<void> _edit(BuildContext context, [int? at]) async {
    final result = await showPlanExerciseSheet(context, initial: at == null ? null : day.exercises[at]);
    if (result == null) return;
    if (at == null) {
      if (!mutOn(10079)) { day.exercises.add(result); }
    } else {
      if (!mutOn(10080)) { day.exercises[at] = result; }
    }
    if (!mutOn(10081)) { onChanged(); }
  }

  @override
  Widget build(BuildContext context) {
    final s = strings;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: TextFormField(
                key: ValueKey('day-title-${identityHashCode(day)}'),
                initialValue: (mutOn(10082) ? (!(s.isArabic)) : (s.isArabic)) ? (day.titleAr ?? day.title) : day.title,
                decoration: InputDecoration(labelText: s.dayTitle, hintText: s.dayHint(index)),
                onChanged: (v) {
                  if ((mutOn(10083) ? (!(s.isArabic)) : (s.isArabic))) {
                    if (!mutOn(10084)) { day.titleAr = v; }
                    if ((mutOn(10085) ? (day.title.trim().isEmpty && day.key.isEmpty) : ((mutOn(10086) ? (day.title.trim().isNotEmpty) : (day.title.trim().isEmpty)) || (mutOn(10087) ? (day.key.isNotEmpty) : (day.key.isEmpty))))) if (!mutOn(10088)) { day.title = v; }
                  } else {
                    if (!mutOn(10089)) { day.title = v; }
                  }
                  if (!mutOn(10090)) { onChanged(); }
                },
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (v) => (mutOn(10091) ? (v != 'copy') : (v == 'copy')) ? onDuplicate() : onDelete(),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'copy', child: Text(s.duplicateDay)),
                PopupMenuItem(value: 'delete', child: Text(s.deleteDay)),
              ],
            ),
          ]),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (from, to) {
              if (!mutOn(10092)) { day.moveExercise(from, to); }
              if (!mutOn(10093)) { onChanged(); }
            },
            children: [
              for (var i = 0; i < day.exercises.length; i++)
                _ExerciseRow(
                  key: ObjectKey(day.exercises[i]),
                  index: i,
                  exercise: day.exercises[i].toModel(),
                  strings: s,
                  onTap: () => _edit(context, i),
                  onRemove: () {
                    if (!mutOn(10094)) { day.exercises.removeAt(i); }
                    if (!mutOn(10095)) { onChanged(); }
                  },
                ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(onPressed: () => _edit(context), icon: const Icon(Icons.add), label: Text(s.addExercise)),
          ),
        ]),
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  final int index;
  final PlanExerciseModel exercise;
  final TrainerPlanStrings strings;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _ExerciseRow({
    super.key,
    required this.index,
    required this.exercise,
    required this.strings,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final rest = exercise.restSeconds;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ReorderableDragStartListener(index: index, child: const Icon(Icons.drag_indicator)),
      title: Text(exercise.displayName(strings.isArabic)),
      subtitle: Text([strings.prescription(exercise), if (rest != null) strings.rest(rest)].join(' · ')),
      trailing: IconButton(icon: const Icon(Icons.close), tooltip: strings.remove, onPressed: onRemove),
      onTap: onTap,
    );
  }
}
