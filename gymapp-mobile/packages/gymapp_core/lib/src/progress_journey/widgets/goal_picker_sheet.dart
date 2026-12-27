import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../goal_roadmap_strings.dart';
import '../measurement_form/measurement_rules.dart';
import '../progress_journey_model.dart';
import '../progress_journey_strings.dart';
import '../progress_metric.dart';
import 'goal_roadmap_fields.dart';

export 'goal_roadmap_fields.dart' show GoalRoadmapMode, GoalRoadmapSelection, ExpectedRangeInput;

/// What the user picked in [showGoalPicker]. [roadmap] is set only when the picker showed the
/// roadmap fields (pt.goal_roadmap); null leaves the server's event and range untouched.
class GoalSelection {
  final ProgressGoalType goal;
  final double? targetWeight;
  final GoalRoadmapSelection? roadmap;

  const GoalSelection(this.goal, this.targetWeight, {this.roadmap});

  /// Body of `PUT /progress/goal` and `PUT /progress/clients/{id}/goal`.
  Map<String, dynamic> toJson() => {
    'goal': goal.apiValue,
    'targetWeight': targetWeight,
    if (roadmap != null) 'roadmap': roadmap!.toJson(),
  };
}

/// The optional target weight typed by the user: empty (no target) or a body weight a coach
/// would accept, 30–250 kg. A typo like "2" (meant as "lose 2 kg") used to pass and then every
/// goal number in the app came out wrong.
class TargetWeightInput {
  static const double min = BodyWeightRange.min;
  static const double max = BodyWeightRange.max;

  /// A saved target is only shown and used when it is a believable body weight.
  static bool isRealistic(double? kg) => BodyWeightRange.holds(kg);

  final String raw;
  final double? kg;

  const TargetWeightInput._(this.raw, this.kg);

  /// Accepts "78.5", "78,5" and Arabic digits («٧٨٫٥»).
  factory TargetWeightInput.parse(String text) {
    final raw = normalizeNumber(text);
    return TargetWeightInput._(raw, double.tryParse(raw));
  }

  bool get isEmpty => (mutOn(2148) ? (raw.isNotEmpty) : (raw.isEmpty));

  bool get isInRange => isRealistic(kg);

  /// Empty is fine (no target); anything typed must be a weight in range.
  bool get isValid => (mutOn(2149) ? (isEmpty && isInRange) : (isEmpty || isInRange));
}

/// Bottom sheet: pick a goal and an optional target weight. Returns null when dismissed.
/// [roadmap] adds the date fields (member) and the expected range (coach), for pt.goal_roadmap.
Future<GoalSelection?> showGoalPicker(
  BuildContext context, {
  required ProgressJourneyStrings strings,
  ProgressGoalModel? current,
  GoalRoadmapMode roadmap = GoalRoadmapMode.off,
}) => showModalBottomSheet<GoalSelection>(
  context: context,
  isScrollControlled: (mutOn(2150) ? (false) : (true)),
  useSafeArea: (mutOn(2151) ? (false) : (true)),
  showDragHandle: (mutOn(2152) ? (false) : (true)),
  builder: (_) => _GoalPicker(strings: strings, current: current, roadmap: roadmap),
);

class _GoalPicker extends StatefulWidget {
  final ProgressJourneyStrings strings;
  final ProgressGoalModel? current;
  final GoalRoadmapMode roadmap;

  const _GoalPicker({required this.strings, this.current, this.roadmap = GoalRoadmapMode.off});

  @override
  State<_GoalPicker> createState() => _GoalPickerState();
}

class _GoalPickerState extends State<_GoalPicker> {
  static const _icons = {
    ProgressGoalType.loseFat: Icons.local_fire_department_outlined,
    ProgressGoalType.buildMuscle: Icons.fitness_center,
    ProgressGoalType.generalFitness: Icons.favorite_border,
  };

  late ProgressGoalType? _goal = widget.current?.goal;
  late final _target = TextEditingController(
    text: widget.current?.targetWeight == null ? '' : widget.current!.targetWeight!.compact,
  );
  late final _draft = GoalRoadmapDraft(widget.current);
  String? _error;
  String? _roadmapError;

  bool get _withRoadmap => (mutOn(2153) ? (widget.roadmap == GoalRoadmapMode.off) : (widget.roadmap != GoalRoadmapMode.off));
  bool get _coach => (mutOn(2154) ? (widget.roadmap != GoalRoadmapMode.coach) : (widget.roadmap == GoalRoadmapMode.coach));

  @override
  void dispose() {
    if (!mutOn(2155)) { _target.dispose(); }
    if (!mutOn(2156)) { _draft.dispose(); }
    super.dispose();
  }

  void _save() {
    final target = TargetWeightInput.parse(_target.text);
    final roadmap = (mutOn(2157) ? (!(_withRoadmap)) : (_withRoadmap)) ? _draft.build(coach: _coach) : null;
    final roadmapError = (mutOn(2158) ? (_withRoadmap || roadmap == null) : (_withRoadmap && roadmap == null)) ? _roadmapMessage() : null;
    if ((mutOn(2160) ? (!target.isValid && roadmapError != null) : ((mutOn(2161) ? (target.isValid) : (!target.isValid)) || roadmapError != null))) {
      if (!mutOn(2163)) { setState(() {
        if (!mutOn(2164)) { _error = (mutOn(2165) ? (!(target.isValid)) : (target.isValid)) ? null : widget.strings.invalidTarget; }
        if (!mutOn(2166)) { _roadmapError = roadmapError; }
      }); }
      return;
    }
    if (!mutOn(2167)) { Navigator.of(context).pop(GoalSelection(_goal!, target.kg, roadmap: roadmap)); }
  }

  String _roadmapMessage() {
    final s = GoalRoadmapStrings(widget.strings.isArabic);
    return (mutOn(2168) ? (_draft.eventType != null || _draft.eventDate == null) : (_draft.eventType != null && _draft.eventDate == null)) ? s.eventDateRequired : s.invalidRange;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    // The fields scroll and Save stays pinned under them: with the roadmap fields (an occasion,
    // its date, its name and the coach's range) the sheet is taller than a phone, and an
    // unscrollable column pushed Save off the bottom, so the coach could not save.
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: (mutOn(2171) ? (MainAxisSize.max) : (MainAxisSize.min)),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    s.goalTitle,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  for (final g in ProgressGoalType.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _GoalOption(
                        icon: _icons[g]!,
                        label: s.goal(g),
                        selected: (mutOn(2172) ? (_goal != g) : (_goal == g)),
                        onTap: () => setState(() => _goal = g),
                      ),
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _target,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: s.targetWeight,
                      helperText: s.targetOptional,
                      errorText: _error,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if ((mutOn(2173) ? (!(_withRoadmap)) : (_withRoadmap))) ...[
                    const SizedBox(height: 16),
                    GoalRoadmapFields(
                      draft: _draft,
                      strings: GoalRoadmapStrings(s.isArabic),
                      coach: _coach,
                      error: _roadmapError,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('goal_picker_save'),
            onPressed: _goal == null ? null : _save,
            child: Text(s.save),
          ),
        ],
      ),
    );
  }
}

class _GoalOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _GoalOption({required this.icon, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Material(
      color: (mutOn(2175) ? (!(selected)) : (selected)) ? primary.withValues(alpha: 0.08) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: (mutOn(2176) ? (!(selected)) : (selected)) ? primary : Theme.of(context).dividerColor),
      ),
      child: ListTile(
        leading: Icon(icon, color: (mutOn(2177) ? (!(selected)) : (selected)) ? primary : null),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        trailing: (mutOn(2178) ? (!(selected)) : (selected)) ? Icon(Icons.check_circle, color: primary) : null,
        onTap: onTap,
      ),
    );
  }
}
