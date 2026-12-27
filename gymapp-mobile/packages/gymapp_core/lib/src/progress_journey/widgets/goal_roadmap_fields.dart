import 'package:flutter/material.dart';

import '../goal_roadmap_strings.dart';
import '../measurement_form/measurement_rules.dart';
import '../progress_journey_model.dart';

/// Which roadmap fields the goal picker shows (pt.goal_roadmap).
enum GoalRoadmapMode {
  /// Flag off: goal and target only.
  off,

  /// The member: event, date and label.
  member,

  /// The coach: also the expected kg range.
  coach,
}

/// What the picker returns for the roadmap. The API treats a null event as "no date".
class GoalRoadmapSelection {
  final GoalEventType? eventType;
  final DateTime? eventDate;
  final String? eventLabel;
  final double? expectedMinKg;
  final double? expectedMaxKg;

  const GoalRoadmapSelection({this.eventType, this.eventDate, this.eventLabel, this.expectedMinKg, this.expectedMaxKg});

  Map<String, dynamic> toJson() => {
    'eventType': eventType?.apiValue,
    'eventDate': eventType == null || eventDate == null ? null : _date(eventDate!),
    'eventLabel': eventType == null ? null : eventLabel,
    'expectedMinKg': expectedMinKg,
    'expectedMaxKg': expectedMaxKg,
  };

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// The coach's typed range: both empty (none) or 0.5–50 kg with min ≤ max.
class ExpectedRangeInput {
  final double? min;
  final double? max;
  final bool isEmpty;

  const ExpectedRangeInput._(this.min, this.max, this.isEmpty);

  factory ExpectedRangeInput.parse(String min, String max) {
    double? read(String s) => double.tryParse(normalizeNumber(s));
    return ExpectedRangeInput._(read(min), read(max), min.trim().isEmpty && max.trim().isEmpty);
  }

  bool get isValid => isEmpty || (min != null && max != null && min! >= 0.5 && max! <= 50 && min! <= max!);
}

/// Editable roadmap state shared by the picker and its fields.
class GoalRoadmapDraft extends ChangeNotifier {
  GoalEventType? eventType;
  DateTime? eventDate;
  final label = TextEditingController();
  final min = TextEditingController();
  final max = TextEditingController();

  GoalRoadmapDraft(ProgressGoalModel? current, {DateTime? today}) {
    if (_isAhead(current?.eventDate, today ?? DateTime.now())) {
      eventType = current?.eventType;
      eventDate = current?.eventDate;
      label.text = current?.eventLabel ?? '';
    }
    min.text = _kg(current?.expectedMinKg);
    max.text = _kg(current?.expectedMaxKg);
  }

  /// An occasion that has come is over: the server takes only a day after today, so it is left out
  /// and the goal can still be changed.
  static bool _isAhead(DateTime? event, DateTime today) =>
      event != null && event.isAfter(DateTime(today.year, today.month, today.day));

  void pick(GoalEventType? type) {
    eventType = type;
    notifyListeners();
  }

  void date(DateTime value) {
    eventDate = value;
    notifyListeners();
  }

  /// Null when invalid: an event without a date, or a bad range.
  GoalRoadmapSelection? build({required bool coach}) {
    if (eventType != null && eventDate == null) return null;
    final range = ExpectedRangeInput.parse(min.text, max.text);
    if (coach && !range.isValid) return null;
    final text = label.text.trim();
    return GoalRoadmapSelection(
      eventType: eventType,
      eventDate: eventDate,
      eventLabel: text.isEmpty ? null : text,
      expectedMinKg: coach ? range.min : null,
      expectedMaxKg: coach ? range.max : null,
    );
  }

  @override
  void dispose() {
    label.dispose();
    min.dispose();
    max.dispose();
    super.dispose();
  }

  static String _kg(double? kg) => kg == null ? '' : (kg == kg.roundToDouble() ? kg.toStringAsFixed(0) : '$kg');
}

/// Event chips, date button, optional label and (coach) the expected range.
class GoalRoadmapFields extends StatelessWidget {
  final GoalRoadmapDraft draft;
  final GoalRoadmapStrings strings;
  final bool coach;
  final String? error;

  const GoalRoadmapFields({super.key, required this.draft, required this.strings, required this.coach, this.error});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings.eventSection,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _EventChips(draft: draft, strings: strings),
          if (draft.eventType != null) ...[
            const SizedBox(height: 8),
            _DateButton(draft: draft, strings: strings),
            const SizedBox(height: 8),
            TextField(
              key: const Key('goal_event_label'),
              controller: draft.label,
              maxLength: 40,
              decoration: InputDecoration(labelText: strings.eventLabel, border: const OutlineInputBorder()),
            ),
          ],
          if (coach) _RangeFields(draft: draft, strings: strings),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
        ],
      ),
    );
  }
}

class _EventChips extends StatelessWidget {
  final GoalRoadmapDraft draft;
  final GoalRoadmapStrings strings;

  const _EventChips({required this.draft, required this.strings});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      ChoiceChip(label: Text(strings.noEvent), selected: draft.eventType == null, onSelected: (_) => draft.pick(null)),
      for (final type in GoalEventType.values)
        ChoiceChip(
          key: Key('goal_event_${type.apiValue}'),
          label: Text(strings.event(type)),
          selected: draft.eventType == type,
          onSelected: (_) => draft.pick(type),
        ),
    ],
  );
}

class _DateButton extends StatelessWidget {
  final GoalRoadmapDraft draft;
  final GoalRoadmapStrings strings;

  const _DateButton({required this.draft, required this.strings});

  @override
  Widget build(BuildContext context) {
    final date = draft.eventDate;
    final label = date == null ? strings.pickDate : MaterialLocalizations.of(context).formatMediumDate(date);
    return OutlinedButton.icon(
      key: const Key('goal_event_date'),
      icon: const Icon(Icons.event),
      label: Text(label),
      onPressed: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: date ?? now.add(const Duration(days: 60)),
          firstDate: now.add(const Duration(days: 1)),
          lastDate: now.add(const Duration(days: 730)),
        );
        if (picked != null) draft.date(picked);
      },
    );
  }
}

class _RangeFields extends StatelessWidget {
  final GoalRoadmapDraft draft;
  final GoalRoadmapStrings strings;

  const _RangeFields({required this.draft, required this.strings});

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String label) => InputDecoration(labelText: label, border: const OutlineInputBorder());
    const kb = TextInputType.numberWithOptions(decimal: true);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings.expectedSection,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('goal_expected_min'),
                  controller: draft.min,
                  keyboardType: kb,
                  decoration: deco(strings.expectedMin),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('goal_expected_max'),
                  controller: draft.max,
                  keyboardType: kb,
                  decoration: deco(strings.expectedMax),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(strings.expectedHint, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
