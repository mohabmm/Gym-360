import 'package:flutter/widgets.dart';

import '../../models/body_metric_model.dart';
import '../progress_journey.dart';
import '../progress_journey_model.dart';
import '../progress_metric.dart';
import 'measurement_rules.dart';

/// Change of one metric against its last reading (for the live chip and the saved summary).
class LiveChange {
  final ProgressMetric metric;
  final MetricValue delta;
  final ChangeTone tone;

  const LiveChange(this.metric, this.delta, this.tone);
}

/// Text fields, focus order and validation for one check-in (weight, body fat, tape, notes).
class MeasurementFormController extends ChangeNotifier {
  final Map<ProgressMetric, TextEditingController> fields = {
    for (final m in checkInMetrics) m: TextEditingController(),
  };
  final Map<ProgressMetric, FocusNode> focus = {for (final m in checkInMetrics) m: FocusNode()};
  final TextEditingController notes = TextEditingController();

  Map<ProgressMetric, LastReading> _last = const {};
  ProgressGoalType? _goal;

  /// What [fillFromDay] put in each field: as long as it is still there, it belongs to that day.
  final Map<TextEditingController, String> _fromDay = {};

  MeasurementFormController() {
    for (final c in [...fields.values, notes]) {
      c.addListener(notifyListeners);
    }
  }

  /// Feeds the client's history (last values + goal) once the journey loads.
  void useJourney(ProgressJourney? journey) {
    _last = lastReadings(journey);
    _goal = journey?.goalType;
  }

  LastReading? last(ProgressMetric m) => _last[m];

  /// True when there is any earlier reading (the "Same as last" row is shown).
  bool get hasLastReadings => _last.isNotEmpty;

  /// True while some empty field has a last reading to copy.
  bool get canCopyLast => checkInMetrics.any((m) => _last[m] != null && fields[m]!.text.trim().isEmpty);

  /// Fills every empty field with its last reading, so only what changed needs editing.
  /// Typed values are kept. Tape is often re-measured only in part.
  void copyLast() {
    for (final m in checkInMetrics) {
      final before = _last[m];
      final field = fields[m]!;
      if (before != null && field.text.trim().isEmpty) field.text = before.value.compact;
    }
  }

  /// The day already has a check-in: fill the empty fields with it, so saving again (which
  /// replaces that day's entry) keeps what was recorded and only changes what is edited. What an
  /// earlier day had filled in is taken out first; what the person typed stays.
  void fillFromDay(ProgressJourney? journey, DateTime day) {
    _takeBackFilled();
    final entry = (journey?.entries ?? const <BodyMetricEntryModel>[])
        .where((e) => _sameDay(ProgressJourney.dateOf(e), day))
        .lastOrNull;
    if (entry == null) return;
    for (final m in checkInMetrics) {
      _fill(fields[m]!, m.valueOf(entry)?.compact);
    }
    _fill(notes, entry.notes?.trim());
  }

  void _fill(TextEditingController field, String? recorded) {
    if (recorded == null || recorded.isEmpty) return;
    if (field.text.trim().isNotEmpty) return;
    _fromDay[field] = recorded;
    field.text = recorded;
  }

  void _takeBackFilled() {
    final filled = Map.of(_fromDay);
    _fromDay.clear();
    filled.forEach((field, recorded) {
      if (field.text == recorded) field.clear();
    });
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  /// Adds a ready-made note on its own line (once).
  void addNote(String text) {
    final current = notes.text.trim();
    if (current.contains(text)) return;
    notes.text = current.isEmpty ? text : '$current\n$text';
  }

  MetricCheck check(ProgressMetric m) => checkMetric(m, fields[m]!.text, previous: _last[m]?.value);

  /// Live change vs the last reading; null without both values.
  LiveChange? change(ProgressMetric m) {
    final now = check(m);
    final before = _last[m];
    if (!now.isValid || before == null) return null;
    final delta = now.value! - before.value;
    return LiveChange(m, MetricValue(delta, unitOf(m)), m.toneFor(delta, _goal));
  }

  /// The unit the form records [m] in.
  static String unitOf(ProgressMetric m) => switch (m) {
        ProgressMetric.weight => MetricValue.kg,
        ProgressMetric.bodyFat => '%',
        _ => 'cm',
      };

  int get filledCount => checkInMetrics.where((m) => check(m).isValid).length;

  bool get hasErrors => checkInMetrics.any((m) => check(m).outOfRange);

  /// Something was typed, changed or cleared since the day's own numbers were filled in.
  bool get isDirty => [...fields.values, notes].any((c) => c.text.trim() != (_fromDay[c] ?? ''));

  bool get canSubmit => filledCount > 0 && !hasErrors;

  /// Changes for every filled metric that has a last reading, in form order.
  List<LiveChange> get changes => checkInMetrics.map(change).whereType<LiveChange>().toList();

  double? _value(ProgressMetric m) => check(m).isValid ? check(m).value : null;

  /// The reading part of the body-metric request: weight, body fat, tape (cm) and notes.
  Map<String, dynamic> reading() {
    final tape = {for (final m in checkInTapeMetrics) apiKeyOf(m): _value(m)};
    final hasTape = tape.values.any((v) => v != null);
    final note = notes.text.trim();
    return {
      'weight': _value(ProgressMetric.weight),
      'weightUnit': 'kg',
      'bodyFatPercentage': _value(ProgressMetric.bodyFat),
      'measurements': hasTape ? {...tape, 'measurementUnit': 'cm'} : null,
      'notes': note.isEmpty ? null : note,
    };
  }

  @override
  void dispose() {
    for (final c in [...fields.values, notes]) {
      c.dispose();
    }
    for (final f in focus.values) {
      f.dispose();
    }
    super.dispose();
  }
}
