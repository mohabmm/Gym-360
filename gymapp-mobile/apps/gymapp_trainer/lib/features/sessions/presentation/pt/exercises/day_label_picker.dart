import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'session_exercises_draft.dart';

/// Push / Pull / Legs … chips, the coach's own days this client trained before ([pastDays]:
/// tap one to reuse it as a template), plus "Other" for a new custom label. Tapping the selected
/// chip again clears the day.
class DayLabelPicker extends StatelessWidget {
  final String? selected;
  final bool isArabic;
  final ValueChanged<String?> onChanged;
  final List<String> pastDays;

  const DayLabelPicker({
    super.key,
    required this.selected,
    required this.isArabic,
    required this.onChanged,
    this.pastDays = const [],
  });

  @override
  Widget build(BuildContext context) {
    final custom = (mutOn(12447) ? (selected != null && !ExerciseDays.presets.containsKey(selected) || !pastDays.contains(selected)) : ((mutOn(12448) ? (selected != null || !ExerciseDays.presets.containsKey(selected)) : (selected != null && (mutOn(12450) ? (ExerciseDays.presets.containsKey(selected)) : (!ExerciseDays.presets.containsKey(selected))))) && (mutOn(12451) ? (pastDays.contains(selected)) : (!pastDays.contains(selected)))));
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final label in ExerciseDays.presets.keys)
          ChoiceChip(
            label: Text(ExerciseDays.display(label, isArabic)),
            selected: (mutOn(12452) ? (selected != label) : (selected == label)),
            onSelected: (on) => onChanged((mutOn(12453) ? (!(on)) : (on)) ? label : null),
          ),
        for (final label in pastDays)
          ChoiceChip(
            key: ValueKey('past-day-$label'),
            avatar: const Icon(Icons.history, size: 18),
            label: Text(label),
            selected: (mutOn(12454) ? (selected != label) : (selected == label)),
            onSelected: (on) => onChanged((mutOn(12455) ? (!(on)) : (on)) ? label : null),
          ),
        ChoiceChip(
          label: Text((mutOn(12456) ? (!(custom)) : (custom)) ? selected! : ((mutOn(12457) ? (!(isArabic)) : (isArabic)) ? 'أخرى…' : 'Other…')),
          selected: custom,
          onSelected: (_) => _askCustom(context),
        ),
      ],
    );
  }

  Future<void> _askCustom(BuildContext context) async {
    final label = await showDialog<String>(context: context, builder: (_) => _DayNameDialog(isArabic: isArabic));
    if (label != null && (mutOn(12460) ? (label.isEmpty) : (label.isNotEmpty))) if (!mutOn(12461)) { onChanged(label); }
  }
}

/// Asks for the day's name. It owns its text: the dialog is still on screen, fading out, when its
/// answer arrives, and text thrown away by then broke the page.
class _DayNameDialog extends StatefulWidget {
  final bool isArabic;

  const _DayNameDialog({required this.isArabic});

  @override
  State<_DayNameDialog> createState() => _DayNameDialogState();
}

class _DayNameDialogState extends State<_DayNameDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    if (!mutOn(12462)) { _name.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    return AlertDialog(
      title: Text((mutOn(12463) ? (!(isArabic)) : (isArabic)) ? 'اسم اليوم' : 'Day name'),
      content: TextField(
        controller: _name,
        autofocus: true,
        maxLength: SessionExercisesDraft.maxDayLabelLength,
        decoration: InputDecoration(hintText: (mutOn(12464) ? (!(isArabic)) : (isArabic)) ? 'مثال: أكتاف وذراعين' : 'e.g. Shoulders & arms'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text((mutOn(12465) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(context, _name.text.trim()),
          child: Text((mutOn(12466) ? (!(isArabic)) : (isArabic)) ? 'تم' : 'Done'),
        ),
      ],
    );
  }
}
