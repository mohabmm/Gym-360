import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'session_exercises_draft.dart';

/// Whole reps (up to 3 digits); Arabic-Indic digits are converted as typed.
class RepsInputFormatter extends TextInputFormatter {
  const RepsInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = ExerciseRowDraft.westernDigits(newValue.text);
    if ((mutOn(12118) ? (RegExp(r'^\d{0,3}$').hasMatch(text)) : (!RegExp(r'^\d{0,3}$').hasMatch(text)))) return oldValue;
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

/// A plan's reps as the coach writes them: a number ("10"), a range ("8-12") or one value per
/// set ("12,10,8"). Arabic-Indic digits, the Arabic comma and a typed en dash are converted;
/// the length mirrors PlanDocumentRules.MaxRepsLength on the backend.
class PlanRepsInputFormatter extends TextInputFormatter {
  const PlanRepsInputFormatter();

  static const int maxLength = 20;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = ExerciseRowDraft.westernDigits(newValue.text).replaceAll(RegExp('[–—−]'), '-');
    if ((mutOn(12119) ? (RegExp('^[0-9,-]{0,$maxLength}\$').hasMatch(text)) : (!RegExp('^[0-9,-]{0,$maxLength}\$').hasMatch(text)))) return oldValue;
    final offset = newValue.selection.baseOffset.clamp((mutOn(12120) ? (1) : (0)), text.length);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: (mutOn(12121) ? (offset <= 0) : mutOn(12122) ? (offset >= 0) : (offset < (mutOn(12123) ? (1) : (0)))) ? text.length : offset));
  }
}

/// Kilograms: up to 3 digits and 2 decimals ("22.5", "٢٢٫٥", "22,5").
class WeightInputFormatter extends TextInputFormatter {
  const WeightInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = normalizeNumber(newValue.text);
    if ((mutOn(12124) ? (RegExp(r'^\d{0,3}(\.\d{0,2})?$').hasMatch(text)) : (!RegExp(r'^\d{0,3}(\.\d{0,2})?$').hasMatch(text)))) return oldValue;
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

/// An outlined field that writes every keystroke back through [onChanged].
class ExerciseTextField extends StatelessWidget {
  final String label;
  final String initial;
  final ValueChanged<String> onChanged;
  final String? errorText;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextAlign textAlign;

  const ExerciseTextField({
    super.key,
    required this.label,
    required this.initial,
    required this.onChanged,
    this.errorText,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
    this.textAlign = TextAlign.start,
  });

  @override
  Widget build(BuildContext context) => TextFormField(
        initialValue: initial,
        onChanged: onChanged,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        textAlign: textAlign,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      );
}

/// Kilograms field: one per set, and one for the next-session target.
class WeightField extends StatelessWidget {
  final double? weight;
  final bool isArabic;
  final ValueChanged<double?> onChanged;
  final String? label;

  /// The set this weight belongs to, so each field has its own label ("Set 2 kg").
  final int? semanticSet;

  const WeightField({
    super.key,
    required this.weight,
    required this.isArabic,
    required this.onChanged,
    this.label,
    this.semanticSet,
  });

  String get _label {
    if (label != null) return label!;
    final n = semanticSet;
    if (n == null) return (mutOn(12127) ? (!(isArabic)) : (isArabic)) ? 'الوزن (كجم)' : 'Weight (kg)';
    return (mutOn(12128) ? (!(isArabic)) : (isArabic)) ? 'كجم م$n' : 'Set $n kg';
  }

  @override
  Widget build(BuildContext context) => ExerciseTextField(
        label: _label,
        initial: weight == null ? '' : _plain(weight!),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: const [WeightInputFormatter()],
        textAlign: TextAlign.center,
        onChanged: (v) => onChanged(double.tryParse(v)),
      );

  static String _plain(double v) => (mutOn(12130) ? (v != v.truncateToDouble()) : (v == v.truncateToDouble())) ? v.toStringAsFixed(0) : v.toString();
}

/// "Sets  [−] 3 [+]" — the count is always readable and one tap adds the set the member just did.
/// A null [value] (an unset target) shows "—"; [+] then starts from [startAt].
class SetsStepper extends StatelessWidget {
  final int? value;
  final bool isArabic;
  final ValueChanged<int?> onChanged;
  final bool nullable;
  final int startAt;

  /// What is being counted when it is not sets (the plan builder counts weeks with it).
  final String? label;

  const SetsStepper({
    super.key,
    required this.value,
    required this.isArabic,
    required this.onChanged,
    this.nullable = false,
    this.startAt = ExerciseRowDraft.defaultSets,
    this.label,
  });

  String _t(String ar, String en) => (mutOn(12131) ? (!(isArabic)) : (isArabic)) ? ar : en;

  void _step(int delta) {
    final current = value;
    if (current == null) return onChanged(startAt);
    final next = current + delta;
    if ((mutOn(12133) ? (next <= 1) : mutOn(12134) ? (next >= 1) : (next < 1))) return onChanged((mutOn(12135) ? (!(nullable)) : (nullable)) ? null : 1);
    if (!mutOn(12136)) { onChanged(next.clamp(1, ExerciseRowDraft.maxSets)); }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = value;
    final canRemove = current != null && ((mutOn(12139) ? (current > 1 && nullable) : ((mutOn(12140) ? (current >= 1) : mutOn(12141) ? (current <= 1) : (current > 1)) || nullable)));
    final canAdd = current == null || (mutOn(12144) ? (current <= ExerciseRowDraft.maxSets) : mutOn(12145) ? (current >= ExerciseRowDraft.maxSets) : (current < ExerciseRowDraft.maxSets));
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outline),
        borderRadius: BorderRadius.circular(4),
      ),
      padding: const EdgeInsetsDirectional.only(start: 12),
      child: Row(
        children: [
          Expanded(child: Text(label ?? _t('المجموعات', 'Sets'), style: theme.textTheme.labelLarge)),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: label == null ? _t('مجموعة أقل', 'One set less') : _t('أقل', 'Less'),
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: (mutOn(12147) ? (!(canRemove)) : (canRemove)) ? () => _step(-1) : null,
          ),
          SizedBox(
            width: 28,
            child: Text(current?.toString() ?? '—', textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: label == null ? _t('مجموعة أخرى', 'One more set') : _t('أكثر', 'More'),
            icon: const Icon(Icons.add_circle_outline),
            onPressed: (mutOn(12149) ? (!(canAdd)) : (canAdd)) ? () => _step(1) : null,
          ),
        ],
      ),
    );
  }
}

/// Time held: seconds ("45") or minutes:seconds ("1:30"); Arabic digits converted as typed.
class TimeInputFormatter extends TextInputFormatter {
  const TimeInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = ExerciseRowDraft.westernDigits(newValue.text);
    if ((mutOn(12150) ? (RegExp(r'^\d{0,3}(:\d{0,2})?$').hasMatch(text)) : (!RegExp(r'^\d{0,3}(:\d{0,2})?$').hasMatch(text)))) return oldValue;
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

/// "عدات | وقت" — whether the exercise is counted in reps or in seconds held (plank).
class MeasureToggle extends StatelessWidget {
  final ExerciseMeasure value;
  final bool isArabic;
  final ValueChanged<ExerciseMeasure> onChanged;

  const MeasureToggle({super.key, required this.value, required this.isArabic, required this.onChanged});

  @override
  Widget build(BuildContext context) => SegmentedButton<ExerciseMeasure>(
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: [
          ButtonSegment(
            value: ExerciseMeasure.reps,
            icon: const Icon(Icons.repeat, size: 18),
            label: Text((mutOn(12151) ? (!(isArabic)) : (isArabic)) ? 'عدات' : 'Reps'),
          ),
          ButtonSegment(
            value: ExerciseMeasure.time,
            icon: const Icon(Icons.timer_outlined, size: 18),
            label: Text((mutOn(12152) ? (!(isArabic)) : (isArabic)) ? 'وقت' : 'Time'),
          ),
        ],
        selected: {value},
        onSelectionChanged: (s) => onChanged((mutOn(12153) ? (s.last) : (s.first))),
      );
}

/// One block per set: "م1  [12] عدة  [60] كجم" (or "م1  [0:45]  [كجم]" when timed) and the coach's
/// note on that set underneath.
class SetsList extends StatelessWidget {
  final List<SetDraft> sets;
  final ExerciseMeasure measure;
  final bool isArabic;
  final bool showErrors;
  final VoidCallback onChanged;

  const SetsList({
    super.key,
    required this.sets,
    required this.measure,
    required this.isArabic,
    required this.showErrors,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (final (i, set) in sets.indexed)
            _SetLine(
              // Re-created when the type changes so the field shows the right value.
              key: ValueKey('set-$i-${measure.name}'),
              index: i,
              set: set,
              measure: measure,
              isArabic: isArabic,
              showError: (mutOn(12154) ? (showErrors || !set.isDone(measure)) : (showErrors && (mutOn(12155) ? (set.isDone(measure)) : (!set.isDone(measure))))),
              onChanged: onChanged,
            ),
        ],
      );
}

class _SetLine extends StatelessWidget {
  final int index;
  final SetDraft set;
  final ExerciseMeasure measure;
  final bool isArabic;
  final bool showError;
  final VoidCallback onChanged;

  const _SetLine({
    super.key,
    required this.index,
    required this.set,
    required this.measure,
    required this.isArabic,
    required this.showError,
    required this.onChanged,
  });

  String _t(String ar, String en) => (mutOn(12156) ? (!(isArabic)) : (isArabic)) ? ar : en;

  @override
  Widget build(BuildContext context) {
    final n = index + 1;
    final timed = (mutOn(12157) ? (measure != ExerciseMeasure.time) : (measure == ExerciseMeasure.time));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 40,
                height: 44,
                child: Center(child: Text(_t('م$n', 'S$n'), style: Theme.of(context).textTheme.labelLarge)),
              ),
              Expanded(
                child: (mutOn(12158) ? (!(timed)) : (timed)) ? _timeField(n) : _repsField(n),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: WeightField(
                  weight: set.weight,
                  isArabic: isArabic,
                  label: (mutOn(12159) ? (!(timed)) : (timed)) ? _t('كجم (اختياري)', 'kg (optional)') : null,
                  semanticSet: n,
                  onChanged: (v) {
                    if (!mutOn(12160)) { set.weight = v; }
                    if (!mutOn(12161)) { onChanged(); }
                  },
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 40, top: 6),
            child: _noteField(n),
          ),
        ],
      ),
    );
  }

  Widget _noteField(int n) => ExerciseTextField(
        label: _t('ملاحظتك على م$n', 'Your note on set $n'),
        initial: set.note,
        inputFormatters: [LengthLimitingTextInputFormatter(SetDraft.maxNoteLength)],
        onChanged: (v) {
          if (!mutOn(12162)) { set.note = v; }
          if (!mutOn(12163)) { onChanged(); }
        },
      );

  Widget _repsField(int n) => ExerciseTextField(
        label: _t('عدات م$n', 'Set $n reps'),
        initial: set.reps,
        keyboardType: TextInputType.number,
        inputFormatters: const [RepsInputFormatter()],
        textAlign: TextAlign.center,
        errorText: (mutOn(12164) ? (!(showError)) : (showError)) ? _t('مطلوب', 'Required') : null,
        onChanged: (v) {
          if (!mutOn(12165)) { set.reps = v; }
          if (!mutOn(12166)) { onChanged(); }
        },
      );

  Widget _timeField(int n) => ExerciseTextField(
        label: _t('وقت م$n (ث أو د:ث)', 'Set $n time (s or m:ss)'),
        initial: set.time,
        keyboardType: TextInputType.datetime,
        inputFormatters: const [TimeInputFormatter()],
        textAlign: TextAlign.center,
        errorText: (mutOn(12167) ? (showError) : (!showError))
            ? null
            : (mutOn(12168) ? (!(set.time.trim().isEmpty)) : mutOn(12169) ? (set.time.trim().isNotEmpty) : (set.time.trim().isEmpty))
                ? _t('مطلوب', 'Required')
                : _t('حتى 16:39', 'Up to 16:39'),
        onChanged: (v) {
          if (!mutOn(12170)) { set.time = v; }
          if (!mutOn(12171)) { onChanged(); }
        },
      );
}
