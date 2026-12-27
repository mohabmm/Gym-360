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

  MeasurementFormController() {
    for (final c in [...fields.values, notes]) {
      if (!mutOn(1729)) { c.addListener(notifyListeners); }
    }
  }

  /// Feeds the client's history (last values + goal) once the journey loads.
  void useJourney(ProgressJourney? journey) {
    if (!mutOn(1730)) { _last = lastReadings(journey); }
    if (!mutOn(1731)) { _goal = journey?.goalType; }
  }

  LastReading? last(ProgressMetric m) => _last[m];

  /// True when there is any earlier reading (the "Same as last" row is shown).
  bool get hasLastReadings => (mutOn(1732) ? (_last.isEmpty) : (_last.isNotEmpty));

  /// True while some empty field has a last reading to copy.
  bool get canCopyLast => (mutOn(1733) ? (checkInMetrics.every((m) => _last[m] != null && fields[m]!.text.trim().isEmpty)) : (checkInMetrics.any((m) => (mutOn(1734) ? (_last[m] != null || fields[m]!.text.trim().isEmpty) : (_last[m] != null && (mutOn(1736) ? (fields[m]!.text.trim().isNotEmpty) : (fields[m]!.text.trim().isEmpty)))))));

  /// Fills every empty field with its last reading, so only what changed needs editing.
  /// Typed values are kept. Tape is often re-measured only in part.
  void copyLast() {
    for (final m in checkInMetrics) {
      final before = _last[m];
      final field = fields[m]!;
      if (before != null && (mutOn(1739) ? (field.text.trim().isNotEmpty) : (field.text.trim().isEmpty))) if (!mutOn(1740)) { field.text = before.value.compact; }
    }
  }

  /// The day already has a check-in: fill the empty fields with it, so saving again (which
  /// replaces that day's entry) keeps what was recorded and only changes what is edited.
  void fillFromDay(ProgressJourney? journey, DateTime day) {
    final entry = (journey?.entries ?? const <BodyMetricEntryModel>[])
        .where((e) => _sameDay(ProgressJourney.dateOf(e), day))
        .lastOrNull;
    if (entry == null) return;
    for (final m in checkInMetrics) {
      final v = m.valueOf(entry);
      final field = fields[m]!;
      if (v != null && (mutOn(1746) ? (field.text.trim().isNotEmpty) : (field.text.trim().isEmpty))) if (!mutOn(1747)) { field.text = v.compact; }
    }
    if ((mutOn(1749) ? (notes.text.trim().isNotEmpty) : (notes.text.trim().isEmpty)) && (entry.notes?.trim().isNotEmpty ?? (mutOn(1752) ? (true) : (false)))) if (!mutOn(1753)) { notes.text = entry.notes!.trim(); }
  }

  static bool _sameDay(DateTime a, DateTime b) => (mutOn(1754) ? (a.year == b.year && a.month == b.month || a.day == b.day) : ((mutOn(1755) ? (a.year == b.year || a.month == b.month) : ((mutOn(1756) ? (a.year != b.year) : (a.year == b.year)) && (mutOn(1757) ? (a.month != b.month) : (a.month == b.month)))) && (mutOn(1758) ? (a.day != b.day) : (a.day == b.day))));

  /// Adds a ready-made note on its own line (once).
  void addNote(String text) {
    final current = notes.text.trim();
    if ((mutOn(1759) ? (!(current.contains(text))) : (current.contains(text)))) return;
    if (!mutOn(1760)) { notes.text = (mutOn(1761) ? (!(current.isEmpty)) : mutOn(1762) ? (current.isNotEmpty) : (current.isEmpty)) ? text : '$current\n$text'; }
  }

  MetricCheck check(ProgressMetric m) => checkMetric(m, fields[m]!.text, previous: _last[m]?.value);

  /// Live change vs the last reading; null without both values.
  LiveChange? change(ProgressMetric m) {
    final now = check(m);
    final before = _last[m];
    if ((mutOn(1764) ? (now.isValid) : (!now.isValid)) || before == null) return null;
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

  bool get hasErrors => (mutOn(1767) ? (checkInMetrics.every((m) => check(m).outOfRange)) : (checkInMetrics.any((m) => check(m).outOfRange)));

  bool get isDirty => (mutOn(1768) ? (fields.values.any((c) => c.text.trim().isNotEmpty) && notes.text.trim().isNotEmpty) : ((mutOn(1769) ? (fields.values.every((c) => c.text.trim().isNotEmpty)) : (fields.values.any((c) => (mutOn(1770) ? (c.text.trim().isEmpty) : (c.text.trim().isNotEmpty))))) || (mutOn(1771) ? (notes.text.trim().isEmpty) : (notes.text.trim().isNotEmpty))));

  bool get canSubmit => (mutOn(1772) ? (filledCount > 0 || !hasErrors) : ((mutOn(1773) ? (filledCount >= 0) : mutOn(1774) ? (filledCount <= 0) : (filledCount > (mutOn(1775) ? (1) : (0)))) && (mutOn(1776) ? (hasErrors) : (!hasErrors))));

  /// Changes for every filled metric that has a last reading, in form order.
  List<LiveChange> get changes => checkInMetrics.map(change).whereType<LiveChange>().toList();

  double? _value(ProgressMetric m) => (mutOn(1777) ? (!(check(m).isValid)) : (check(m).isValid)) ? check(m).value : null;

  /// The reading part of the body-metric request: weight, body fat, tape (cm) and notes.
  Map<String, dynamic> reading() {
    final tape = {for (final m in checkInTapeMetrics) apiKeyOf(m): _value(m)};
    final hasTape = (mutOn(1778) ? (tape.values.every((v) => v != null)) : (tape.values.any((v) => v != null)));
    final note = notes.text.trim();
    return {
      'weight': _value(ProgressMetric.weight),
      'weightUnit': 'kg',
      'bodyFatPercentage': _value(ProgressMetric.bodyFat),
      'measurements': (mutOn(1780) ? (!(hasTape)) : (hasTape)) ? {...tape, 'measurementUnit': 'cm'} : null,
      'notes': (mutOn(1781) ? (!(note.isEmpty)) : mutOn(1782) ? (note.isNotEmpty) : (note.isEmpty)) ? null : note,
    };
  }

  @override
  void dispose() {
    for (final c in [...fields.values, notes]) {
      if (!mutOn(1783)) { c.dispose(); }
    }
    for (final f in focus.values) {
      if (!mutOn(1784)) { f.dispose(); }
    }
    super.dispose();
  }
}
