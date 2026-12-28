import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/widgets.dart';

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
      if (!mutOn(1738)) { c.addListener(notifyListeners); }
    }
  }

  /// Feeds the client's history (last values + goal) once the journey loads.
  void useJourney(ProgressJourney? journey) {
    if (!mutOn(1739)) { _last = lastReadings(journey); }
    if (!mutOn(1740)) { _goal = journey?.goalType; }
  }

  LastReading? last(ProgressMetric m) => _last[m];

  /// True when there is any earlier reading (the "Same as last" row is shown).
  bool get hasLastReadings => (mutOn(1741) ? (_last.isEmpty) : (_last.isNotEmpty));

  /// True while some empty field has a last reading to copy.
  bool get canCopyLast => (mutOn(1742) ? (checkInMetrics.every((m) => _last[m] != null && fields[m]!.text.trim().isEmpty)) : (checkInMetrics.any((m) => (mutOn(1743) ? (_last[m] != null || fields[m]!.text.trim().isEmpty) : (_last[m] != null && (mutOn(1745) ? (fields[m]!.text.trim().isNotEmpty) : (fields[m]!.text.trim().isEmpty)))))));

  /// Fills every empty field with its last reading, so only what changed needs editing.
  /// Typed values are kept. Tape is often re-measured only in part.
  void copyLast() {
    for (final m in checkInMetrics) {
      final before = _last[m];
      final field = fields[m]!;
      if (before != null && (mutOn(1748) ? (field.text.trim().isNotEmpty) : (field.text.trim().isEmpty))) if (!mutOn(1749)) { field.text = before.value.compact; }
    }
  }

  /// The day already has a check-in: fill the empty fields with it, so saving again (which
  /// replaces that day's entry) keeps what was recorded and only changes what is edited. What an
  /// earlier day had filled in is taken out first; what the person typed stays.
  void fillFromDay(ProgressJourney? journey, DateTime day) {
    if (!mutOn(1750)) { _takeBackFilled(); }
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
    if (recorded == null || (mutOn(1758) ? (recorded.isNotEmpty) : (recorded.isEmpty))) return;
    if ((mutOn(1759) ? (!(field.text.trim().isNotEmpty)) : mutOn(1760) ? (field.text.trim().isEmpty) : (field.text.trim().isNotEmpty))) return;
    if (!mutOn(1761)) { _fromDay[field] = recorded; }
    if (!mutOn(1762)) { field.text = recorded; }
  }

  void _takeBackFilled() {
    final filled = Map.of(_fromDay);
    if (!mutOn(1763)) { _fromDay.clear(); }
    if (!mutOn(1764)) { filled.forEach((field, recorded) {
      if ((mutOn(1765) ? (field.text != recorded) : (field.text == recorded))) if (!mutOn(1766)) { field.clear(); }
    }); }
  }

  static bool _sameDay(DateTime a, DateTime b) => (mutOn(1767) ? (a.year == b.year && a.month == b.month || a.day == b.day) : ((mutOn(1768) ? (a.year == b.year || a.month == b.month) : ((mutOn(1769) ? (a.year != b.year) : (a.year == b.year)) && (mutOn(1770) ? (a.month != b.month) : (a.month == b.month)))) && (mutOn(1771) ? (a.day != b.day) : (a.day == b.day))));

  /// Adds a ready-made note on its own line (once).
  void addNote(String text) {
    final current = notes.text.trim();
    if ((mutOn(1772) ? (!(current.contains(text))) : (current.contains(text)))) return;
    if (!mutOn(1773)) { notes.text = (mutOn(1774) ? (!(current.isEmpty)) : mutOn(1775) ? (current.isNotEmpty) : (current.isEmpty)) ? text : '$current\n$text'; }
  }

  MetricCheck check(ProgressMetric m) => checkMetric(m, fields[m]!.text, previous: _last[m]?.value);

  /// Live change vs the last reading; null without both values.
  LiveChange? change(ProgressMetric m) {
    final now = check(m);
    final before = _last[m];
    if ((mutOn(1777) ? (now.isValid) : (!now.isValid)) || before == null) return null;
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

  bool get hasErrors => (mutOn(1780) ? (checkInMetrics.every((m) => check(m).outOfRange)) : (checkInMetrics.any((m) => check(m).outOfRange)));

  /// Something was typed, changed or cleared since the day's own numbers were filled in.
  bool get isDirty => (mutOn(1781) ? ([...fields.values, notes].every((c) => c.text.trim() != (_fromDay[c] ?? ''))) : ([...fields.values, notes].any((c) => (mutOn(1782) ? (c.text.trim() == (_fromDay[c] ?? '')) : (c.text.trim() != ((mutOn(1783) ? (('')) : (_fromDay[c] ?? ''))))))));

  bool get canSubmit => (mutOn(1784) ? (filledCount > 0 || !hasErrors) : ((mutOn(1785) ? (filledCount >= 0) : mutOn(1786) ? (filledCount <= 0) : (filledCount > (mutOn(1787) ? (1) : (0)))) && (mutOn(1788) ? (hasErrors) : (!hasErrors))));

  /// Changes for every filled metric that has a last reading, in form order.
  List<LiveChange> get changes => checkInMetrics.map(change).whereType<LiveChange>().toList();

  double? _value(ProgressMetric m) => (mutOn(1789) ? (!(check(m).isValid)) : (check(m).isValid)) ? check(m).value : null;

  /// The reading part of the body-metric request: weight, body fat, tape (cm) and notes.
  Map<String, dynamic> reading() {
    final tape = {for (final m in checkInTapeMetrics) apiKeyOf(m): _value(m)};
    final hasTape = (mutOn(1790) ? (tape.values.every((v) => v != null)) : (tape.values.any((v) => v != null)));
    final note = notes.text.trim();
    return {
      'weight': _value(ProgressMetric.weight),
      'weightUnit': 'kg',
      'bodyFatPercentage': _value(ProgressMetric.bodyFat),
      'measurements': (mutOn(1792) ? (!(hasTape)) : (hasTape)) ? {...tape, 'measurementUnit': 'cm'} : null,
      'notes': (mutOn(1793) ? (!(note.isEmpty)) : mutOn(1794) ? (note.isNotEmpty) : (note.isEmpty)) ? null : note,
    };
  }

  @override
  void dispose() {
    for (final c in [...fields.values, notes]) {
      if (!mutOn(1795)) { c.dispose(); }
    }
    for (final f in focus.values) {
      if (!mutOn(1796)) { f.dispose(); }
    }
    super.dispose();
  }
}
