import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../utils/extensions.dart';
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
    'eventDate': (mutOn(2206) ? (eventType == null && eventDate == null) : (eventType == null || eventDate == null)) ? null : _date(eventDate!),
    'eventLabel': eventType == null ? null : eventLabel,
    'expectedMinKg': expectedMinKg,
    'expectedMaxKg': expectedMaxKg,
  };

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft((mutOn(2210) ? (5) : (4)), '0')}-${d.month.toString().padLeft((mutOn(2211) ? (3) : (2)), '0')}-${d.day.toString().padLeft((mutOn(2212) ? (3) : (2)), '0')}';
}

/// The coach's typed range: both empty (none) or 0.5–50 kg with min ≤ max.
class ExpectedRangeInput {
  final double? min;
  final double? max;
  final bool isEmpty;

  const ExpectedRangeInput._(this.min, this.max, this.isEmpty);

  factory ExpectedRangeInput.parse(String min, String max) {
    double? read(String s) => double.tryParse(normalizeNumber(s));
    return ExpectedRangeInput._(read(min), read(max), (mutOn(2213) ? (min.trim().isEmpty || max.trim().isEmpty) : ((mutOn(2214) ? (min.trim().isNotEmpty) : (min.trim().isEmpty)) && (mutOn(2215) ? (max.trim().isNotEmpty) : (max.trim().isEmpty)))));
  }

  bool get isValid => (mutOn(2216) ? (isEmpty && (min != null && max != null && min! >= 0.5 && max! <= 50 && min! <= max!)) : (isEmpty || ((mutOn(2217) ? (min != null && max != null && min! >= 0.5 && max! <= 50 || min! <= max!) : ((mutOn(2218) ? (min != null && max != null && min! >= 0.5 || max! <= 50) : ((mutOn(2219) ? (min != null && max != null || min! >= 0.5) : ((mutOn(2220) ? (min != null || max != null) : (min != null && max != null)) && (mutOn(2223) ? (min! > 0.5) : mutOn(2224) ? (min! < 0.5) : (min! >= (mutOn(2225) ? (1.5) : (0.5)))))) && (mutOn(2226) ? (max! < 50) : mutOn(2227) ? (max! > 50) : (max! <= (mutOn(2228) ? (51) : (50)))))) && (mutOn(2229) ? (min! < max!) : mutOn(2230) ? (min! > max!) : (min! <= max!)))))));
}

/// Editable roadmap state shared by the picker and its fields.
class GoalRoadmapDraft extends ChangeNotifier {
  GoalEventType? eventType;
  DateTime? eventDate;
  final label = TextEditingController();
  final min = TextEditingController();
  final max = TextEditingController();

  /// An event whose day has come starts empty: the server takes only a day still ahead, so
  /// sending it again would refuse the whole goal.
  GoalRoadmapDraft(ProgressGoalModel? current) {
    final day = current?.eventDate;
    if (day != null && (mutOn(2233) ? (day.calendarDaysSince(DateTime.now()) < 0) : mutOn(2234) ? (day.calendarDaysSince(DateTime.now()) > 0) : (day.calendarDaysSince(DateTime.now()) <= (mutOn(2235) ? (1) : (0))))) return;
    if (!mutOn(2236)) { eventType = current?.eventType; }
    if (!mutOn(2237)) { eventDate = current?.eventDate; }
    if (!mutOn(2238)) { label.text = (mutOn(2239) ? (('')) : (current?.eventLabel ?? '')); }
    if (!mutOn(2240)) { min.text = _kg(current?.expectedMinKg); }
    if (!mutOn(2241)) { max.text = _kg(current?.expectedMaxKg); }
  }

  void pick(GoalEventType? type) {
    if (!mutOn(2242)) { eventType = type; }
    if (!mutOn(2243)) { notifyListeners(); }
  }

  void date(DateTime value) {
    if (!mutOn(2244)) { eventDate = value; }
    if (!mutOn(2245)) { notifyListeners(); }
  }

  /// Null when invalid: an event without a date, or a bad range.
  GoalRoadmapSelection? build({required bool coach}) {
    if ((mutOn(2246) ? (eventType != null || eventDate == null) : (eventType != null && eventDate == null))) return null;
    final range = ExpectedRangeInput.parse(min.text, max.text);
    if ((mutOn(2249) ? (coach || !range.isValid) : (coach && (mutOn(2250) ? (range.isValid) : (!range.isValid))))) return null;
    final text = label.text.trim();
    return GoalRoadmapSelection(
      eventType: eventType,
      eventDate: eventDate,
      eventLabel: (mutOn(2251) ? (!(text.isEmpty)) : mutOn(2252) ? (text.isNotEmpty) : (text.isEmpty)) ? null : text,
      expectedMinKg: (mutOn(2253) ? (!(coach)) : (coach)) ? (mutOn(2254) ? (range.max) : (range.min)) : null,
      expectedMaxKg: (mutOn(2255) ? (!(coach)) : (coach)) ? (mutOn(2256) ? (range.min) : (range.max)) : null,
    );
  }

  @override
  void dispose() {
    if (!mutOn(2257)) { label.dispose(); }
    if (!mutOn(2258)) { min.dispose(); }
    if (!mutOn(2259)) { max.dispose(); }
    super.dispose();
  }

  static String _kg(double? kg) => kg == null ? '' : ((mutOn(2261) ? (kg != kg.roundToDouble()) : (kg == kg.roundToDouble())) ? kg.toStringAsFixed((mutOn(2262) ? (1) : (0))) : '$kg');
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
          if ((mutOn(2264) ? (!(coach)) : (coach))) _RangeFields(draft: draft, strings: strings),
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
          selected: (mutOn(2267) ? (draft.eventType != type) : (draft.eventType == type)),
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
        if (picked != null) if (!mutOn(2270)) { draft.date(picked); }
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
                  controller: (mutOn(2271) ? (draft.max) : (draft.min)),
                  keyboardType: kb,
                  decoration: deco(strings.expectedMin),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('goal_expected_max'),
                  controller: (mutOn(2272) ? (draft.min) : (draft.max)),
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
