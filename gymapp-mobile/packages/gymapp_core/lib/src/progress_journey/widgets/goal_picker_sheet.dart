import 'package:flutter/material.dart';

import '../goal_roadmap_strings.dart';
import '../measurement_form/measurement_rules.dart';
import '../progress_journey_model.dart';
import '../progress_journey_strings.dart';
import '../progress_metric.dart';
import '../../widgets/first_problem.dart';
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

  bool get isEmpty => raw.isEmpty;

  bool get isInRange => isRealistic(kg);

  /// Empty is fine (no target); anything typed must be a weight in range.
  bool get isValid => isEmpty || isInRange;
}

/// Where the member stands when the picker opens: the goal they have and their weight today.
class GoalNow {
  final ProgressGoalModel? goal;

  /// Kilograms; lets the picker ask about a target on the wrong side of the goal.
  final double? weight;

  const GoalNow({this.goal, this.weight});
}

/// Bottom sheet: pick a goal and an optional target weight. Returns null when dismissed.
/// [now] fills it with the goal they have.
/// [roadmap] adds the date fields (member) and the expected range (coach), for pt.goal_roadmap.
Future<GoalSelection?> showGoalPicker(
  BuildContext context, {
  required ProgressJourneyStrings strings,
  GoalNow now = const GoalNow(),
  GoalRoadmapMode roadmap = GoalRoadmapMode.off,
}) => showModalBottomSheet<GoalSelection>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _GoalPicker(strings: strings, current: now.goal, roadmap: roadmap, currentWeight: now.weight),
);

class _GoalPicker extends StatefulWidget {
  final ProgressJourneyStrings strings;
  final ProgressGoalModel? current;
  final GoalRoadmapMode roadmap;
  final double? currentWeight;

  const _GoalPicker({required this.strings, this.current, this.roadmap = GoalRoadmapMode.off, this.currentWeight});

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
  final _targetBox = GlobalKey();
  final _roadmapProblem = GlobalKey();

  /// The goal and target already asked about: saving them again means they are meant.
  (ProgressGoalType, double)? _askedAbout;

  bool get _withRoadmap => widget.roadmap != GoalRoadmapMode.off;
  bool get _coach => widget.roadmap == GoalRoadmapMode.coach;

  @override
  void initState() {
    super.initState();
    // Picking the missing day, or no occasion at all, answers what stopped the save.
    _draft.addListener(() {
      if (_roadmapError != null) setState(() => _roadmapError = null);
    });
  }

  @override
  void dispose() {
    _target.dispose();
    _draft.dispose();
    super.dispose();
  }

  void _save() {
    final target = TargetWeightInput.parse(_target.text);
    final roadmap = _withRoadmap ? _draft.build(coach: _coach) : null;
    final roadmapError = _withRoadmap && roadmap == null ? _roadmapMessage() : null;
    if (!target.isValid || roadmapError != null) {
      setState(() {
        _error = target.isValid ? null : widget.strings.invalidTarget;
        _roadmapError = roadmapError;
      });
      showProblem(target.isValid ? _roadmapProblem : _targetBox);
      return;
    }
    if (_isAgainstTheGoal(target)) return;
    Navigator.of(context).pop(GoalSelection(_goal!, target.kg, roadmap: roadmap));
  }

  /// "Lose fat, 95 kg" for someone who weighs 88 is a slip more often than a wish: asked once.
  bool _isAgainstTheGoal(TargetWeightInput target) {
    final doubt = _doubtAbout(target);
    if (doubt == null || _askedAbout == doubt) return false;
    setState(() {
      _askedAbout = doubt;
      _error = widget.strings.targetAgainstGoal(_goal!, widget.currentWeight!);
      _roadmapError = null;
    });
    showProblem(_targetBox);
    return true;
  }

  /// The goal and the target when they pull in different ways.
  (ProgressGoalType, double)? _doubtAbout(TargetWeightInput target) {
    final (weight, wanted) = (widget.currentWeight, target.kg);
    if (weight == null || wanted == null) return null;
    return _goal!.leads(from: weight, to: wanted) ? null : (_goal!, wanted);
  }

  String _roadmapMessage() {
    final s = GoalRoadmapStrings(widget.strings.isArabic);
    return _draft.needsDate ? s.eventDateRequired : s.invalidRange;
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
        mainAxisSize: MainAxisSize.min,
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
                        selected: _goal == g,
                        onTap: () => setState(() => _goal = g),
                      ),
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    key: _targetBox,
                    controller: _target,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: s.targetWeight,
                      helperText: s.targetOptional,
                      errorText: _error,
                      errorMaxLines: 3,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (_withRoadmap) ...[
                    const SizedBox(height: 16),
                    GoalRoadmapFields(
                      draft: _draft,
                      strings: GoalRoadmapStrings(s.isArabic),
                      coach: _coach,
                      problem: _roadmapError == null ? null : Text(_roadmapError!, key: _roadmapProblem),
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
      color: selected ? primary.withValues(alpha: 0.08) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? primary : Theme.of(context).dividerColor),
      ),
      child: ListTile(
        leading: Icon(icon, color: selected ? primary : null),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        trailing: selected ? Icon(Icons.check_circle, color: primary) : null,
        onTap: onTap,
      ),
    );
  }
}
