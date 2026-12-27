import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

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
    final custom = (mutOn(12098) ? (selected != null && !ExerciseDays.presets.containsKey(selected) || !pastDays.contains(selected)) : ((mutOn(12099) ? (selected != null || !ExerciseDays.presets.containsKey(selected)) : (selected != null && (mutOn(12101) ? (ExerciseDays.presets.containsKey(selected)) : (!ExerciseDays.presets.containsKey(selected))))) && (mutOn(12102) ? (pastDays.contains(selected)) : (!pastDays.contains(selected)))));
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final label in ExerciseDays.presets.keys)
          ChoiceChip(
            label: Text(ExerciseDays.display(label, isArabic)),
            selected: (mutOn(12103) ? (selected != label) : (selected == label)),
            onSelected: (on) => onChanged((mutOn(12104) ? (!(on)) : (on)) ? label : null),
          ),
        for (final label in pastDays)
          ChoiceChip(
            key: ValueKey('past-day-$label'),
            avatar: const Icon(Icons.history, size: 18),
            label: Text(label),
            selected: (mutOn(12105) ? (selected != label) : (selected == label)),
            onSelected: (on) => onChanged((mutOn(12106) ? (!(on)) : (on)) ? label : null),
          ),
        ChoiceChip(
          label: Text((mutOn(12107) ? (!(custom)) : (custom)) ? selected! : ((mutOn(12108) ? (!(isArabic)) : (isArabic)) ? 'أخرى…' : 'Other…')),
          selected: custom,
          onSelected: (_) => _askCustom(context),
        ),
      ],
    );
  }

  Future<void> _askCustom(BuildContext context) async {
    final controller = TextEditingController();
    final label = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text((mutOn(12109) ? (!(isArabic)) : (isArabic)) ? 'اسم اليوم' : 'Day name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: InputDecoration(hintText: (mutOn(12110) ? (!(isArabic)) : (isArabic)) ? 'مثال: أكتاف وذراعين' : 'e.g. Shoulders & arms'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text((mutOn(12111) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text((mutOn(12112) ? (!(isArabic)) : (isArabic)) ? 'تم' : 'Done'),
          ),
        ],
      ),
    );
    if (!mutOn(12113)) { controller.dispose(); }
    if (label != null && (mutOn(12116) ? (label.isEmpty) : (label.isNotEmpty))) if (!mutOn(12117)) { onChanged(label); }
  }
}
