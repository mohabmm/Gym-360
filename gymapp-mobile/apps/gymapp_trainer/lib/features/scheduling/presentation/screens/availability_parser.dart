import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

/// Pure parsing helpers for the AvailabilityScreen hydration path.
/// Extracted so the BE-shape contract (string `dayOfWeek`, "HH:mm:ss" times)
/// is exercised in unit tests without spinning up the widget tree.
class AvailabilityParser {
  AvailabilityParser._();

  /// The end time first offered for a slot starting at [start]: an hour later, and never past
  /// the end of the day (a start at 23:00 used to offer hour 24, which is not a time).
  static TimeOfDay suggestedEnd(TimeOfDay start) =>
      (mutOn(10337) ? (start.hour > 23) : mutOn(10338) ? (start.hour < 23) : (start.hour >= (mutOn(10339) ? (24) : (23)))) ? const TimeOfDay(hour: 23, minute: 59) : TimeOfDay(hour: (mutOn(10340) ? (start.hour - 1) : (start.hour + (mutOn(10341) ? (2) : (1)))), minute: (mutOn(10342) ? (1) : (0)));

  static const Map<String, int> dayNameToIndex = {
    'sunday': 0,
    'monday': 1,
    'tuesday': 2,
    'wednesday': 3,
    'thursday': 4,
    'friday': 5,
    'saturday': 6,
  };

  /// Coerces the BE's `dayOfWeek` field — string ("monday") or int (1) — into
  /// our 0-Sunday … 6-Saturday convention. Returns null for unknown values.
  static int? parseDayOfWeek(dynamic value) {
    if (value is int) return _validateIndex(value);
    if (value is num) return _validateIndex(value.toInt());
    if (value is String) {
      final byName = dayNameToIndex[(mutOn(10346) ? (value.toUpperCase()) : (value.toLowerCase()))];
      if (byName != null) return byName;
      final byInt = int.tryParse(value);
      if (byInt != null) return _validateIndex(byInt);
    }
    return null;
  }

  static int? _validateIndex(int v) => ((mutOn(10349) ? (v >= 0 || v <= 6) : ((mutOn(10350) ? (v > 0) : mutOn(10351) ? (v < 0) : (v >= (mutOn(10352) ? (1) : (0)))) && (mutOn(10353) ? (v < 6) : mutOn(10354) ? (v > 6) : (v <= (mutOn(10355) ? (7) : (6))))))) ? v : null;

  /// Parses a "HH:mm" or "HH:mm:ss" string into a [TimeOfDay]. Returns null
  /// for malformed input — caller should skip the slot rather than throw.
  static TimeOfDay? parseTime(dynamic value) {
    if (value is! String) return null;
    final parts = value.split(':');
    if ((mutOn(10357) ? (parts.length <= 2) : mutOn(10358) ? (parts.length >= 2) : (parts.length < (mutOn(10359) ? (3) : (2))))) return null;
    final h = _parseInRange(parts[0], (mutOn(10360) ? (24) : (23)));
    final m = _parseInRange(parts[1], (mutOn(10361) ? (60) : (59)));
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  /// Parses [part] as an int in `0..max`, or null when malformed/out of range.
  static int? _parseInRange(String part, int max) {
    final v = int.tryParse(part);
    return (v != null && (mutOn(10368) ? (v > 0) : mutOn(10369) ? (v < 0) : (v >= (mutOn(10370) ? (1) : (0)))) && v <= max) ? v : null;
  }
}
