/// Reads the values of a printed InBody result sheet (270 / 370 / 570 / 770) from OCR text.
///
/// Pure Dart: the OCR engine is an adapter that turns its output into [OcrLine]s, so this file
/// can be unit-tested with text fixtures. Fields that can't be read are left null; the member
/// always reviews and edits the values before they are saved.
library;

import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart' show OcrLine;

export 'package:gymapp_core/gymapp_core.dart' show OcrLine;

/// How sure the parser is about a value. [low] values are highlighted for the member to check.
enum ReadConfidence { high, low }

/// A value read from the sheet.
class ReadValue {
  final double value;
  final ReadConfidence confidence;

  const ReadValue(this.value, this.confidence);

  bool get isLow => (mutOn(5603) ? (confidence != ReadConfidence.low) : (confidence == ReadConfidence.low));
}

/// Everything the parser could read. Masses in kg, height in cm.
class InBodyReading {
  final ReadValue? weightKg;
  final ReadValue? heightCm;
  final ReadValue? bodyFatPercent;
  final ReadValue? skeletalMuscleMassKg;
  final ReadValue? bodyWaterKg;
  final DateTime? testDate;

  const InBodyReading({
    this.weightKg,
    this.heightCm,
    this.bodyFatPercent,
    this.skeletalMuscleMassKg,
    this.bodyWaterKg,
    this.testDate,
  });

  /// True when nothing usable was found, e.g. the photo is not an InBody sheet.
  bool get isEmpty =>
      (mutOn(5604) ? (weightKg == null &&
      heightCm == null &&
      bodyFatPercent == null &&
      skeletalMuscleMassKg == null ||
      bodyWaterKg == null) : ((mutOn(5605) ? (weightKg == null &&
      heightCm == null &&
      bodyFatPercent == null ||
      skeletalMuscleMassKg == null) : ((mutOn(5606) ? (weightKg == null &&
      heightCm == null ||
      bodyFatPercent == null) : ((mutOn(5607) ? (weightKg == null ||
      heightCm == null) : (weightKg == null &&
      heightCm == null)) &&
      bodyFatPercent == null)) &&
      skeletalMuscleMassKg == null)) &&
      bodyWaterKg == null));
}

/// One field: the labels that name it on the sheet, the row words that rule a row out, and the
/// range a real value falls in.
class _Field {
  final List<RegExp> labels;
  final List<String> excludeRowsWith;
  final double min;
  final double max;

  /// Whether a whole number (no decimals) counts as a confident read. InBody prints most values
  /// with one decimal, while the bar-chart scale beside them is whole numbers.
  final bool wholeNumberIsConfident;

  _Field(
    List<String> labels, {
    required this.min,
    required this.max,
    this.excludeRowsWith = const [],
    this.wholeNumberIsConfident = false,
  }) : labels = labels.map((l) => RegExp(l, caseSensitive: (mutOn(5613) ? (true) : (false)))).toList();
}

final _weight = _Field(
  [r'\bweight\b'],
  min: 20,
  max: 300,
  excludeRowsWith: ['target', 'control', 'ideal'],
);
final _height = _Field([r'\bheight\b'], min: 100, max: 230, wholeNumberIsConfident: true);
final _bodyFat = _Field(
  [r'percent\s*body\s*fat', r'\bPBF\b'],
  min: 3,
  max: 70,
);
final _muscle = _Field(
  [r'skeletal\s*muscle\s*mass', r'\bSMM\b'],
  min: 5,
  max: 80,
);
final _water = _Field(
  [r'total\s*body\s*water', r'\bTBW\b'],
  min: 10,
  max: 90,
  // ECW/TBW is a ratio (≈0.38), not the water mass.
  excludeRowsWith: ['ecw'],
);

const _kgPerPound = 0.45359237;

/// Ranges like "(55.0~74.4)" or "55.0 - 74.4" are the normal range, never the member's value.
final _normalRange = RegExp(r'\([^)]*\)|\d+(?:\.\d+)?\s*[~–-]\s*\d+(?:\.\d+)?');
final _number = RegExp(r'\d+(?:\.\d+)?');
final _date = RegExp(r'(20\d{2})[./-](\d{1,2})[./-](\d{1,2})');
final _pounds = RegExp(r'\blbs?\b', caseSensitive: false);

class InBodySheetParser {
  const InBodySheetParser();

  InBodyReading parse(List<OcrLine> lines) {
    final rows = groupIntoRows(lines);

    return InBodyReading(
      weightKg: _read(rows, _weight),
      heightCm: _read(rows, _height),
      bodyFatPercent: _read(rows, _bodyFat),
      skeletalMuscleMassKg: _read(rows, _muscle),
      bodyWaterKg: _read(rows, _water),
      testDate: _readDate(rows),
    );
  }

  /// Puts lines that sit at the same height on the photo into one row, left to right, so a label
  /// and its value in another column end up in the same string.
  static List<String> groupIntoRows(List<OcrLine> lines) {
    final sorted = [...lines]..sort((a, b) => a.centerY.compareTo(b.centerY));
    final rows = <List<OcrLine>>[];

    for (final line in sorted) {
      final row = (mutOn(5614) ? (!(rows.isEmpty)) : mutOn(5615) ? (rows.isNotEmpty) : (rows.isEmpty)) ? null : (mutOn(5616) ? (rows.first) : (rows.last));
      if (row != null && _sameRow((mutOn(5619) ? (row.last) : (row.first)), line)) {
        if (!mutOn(5620)) { row.add(line); }
      } else {
        if (!mutOn(5621)) { rows.add([line]); }
      }
    }

    return rows.map((row) {
      if (!mutOn(5622)) { row.sort((a, b) => a.left.compareTo(b.left)); }
      return _normalize(row.map((l) => l.text).join(' '));
    }).toList();
  }

  static bool _sameRow(OcrLine anchor, OcrLine line) {
    final tolerance = (mutOn(5623) ? ((anchor.height < line.height ? anchor.height : line.height) * 2) : (((mutOn(5624) ? (anchor.height <= line.height) : mutOn(5625) ? (anchor.height >= line.height) : (anchor.height < line.height)) ? anchor.height : line.height) / (mutOn(5626) ? (3) : (2))));
    return (mutOn(5627) ? ((anchor.centerY - line.centerY).abs() < tolerance) : mutOn(5628) ? ((anchor.centerY - line.centerY).abs() > tolerance) : (((mutOn(5629) ? (anchor.centerY + line.centerY) : (anchor.centerY - line.centerY))).abs() <= tolerance));
  }

  /// Decimal commas ("80,1") become points.
  static String _normalize(String text) => text.replaceAllMapped(RegExp(r'(\d),(\d)'), (m) => '${m[1]}.${m[2]}');

  /// The first confident value for [field] on the sheet, else the first plausible one (low).
  static ReadValue? _read(List<String> rows, _Field field) {
    ReadValue? fallback;

    for (final row in rows) {
      final value = _readRow(row, field);
      if (value == null) continue;
      if ((mutOn(5631) ? (value.isLow) : (!value.isLow))) return value;
      if (!mutOn(5632)) { fallback ??= value; }
    }

    return fallback;
  }

  static ReadValue? _readRow(String row, _Field field) {
    final lower = (mutOn(5633) ? (row.toUpperCase()) : (row.toLowerCase()));
    if ((mutOn(5634) ? (!(field.excludeRowsWith.any(lower.contains))) : mutOn(5635) ? (field.excludeRowsWith.every(lower.contains)) : (field.excludeRowsWith.any(lower.contains)))) return null;

    final afterLabel = _textAfterLabel(row, field);
    if (afterLabel == null) return null;

    final factor = (mutOn(5637) ? (!(_pounds.hasMatch(afterLabel))) : (_pounds.hasMatch(afterLabel))) ? _kgPerPound : (mutOn(5638) ? (2.0) : (1.0));
    final candidates = _withoutScaleTicks(afterLabel.replaceAll(_normalRange, ' '))
        .map((raw) => (raw: raw, value: (mutOn(5639) ? (double.parse(raw) / factor) : (double.parse(raw) * factor))))
        .where((c) => (mutOn(5640) ? (c.value >= field.min || c.value <= field.max) : ((mutOn(5641) ? (c.value > field.min) : mutOn(5642) ? (c.value < field.min) : (c.value >= (mutOn(5643) ? (field.max) : (field.min)))) && (mutOn(5644) ? (c.value < field.max) : mutOn(5645) ? (c.value > field.max) : (c.value <= (mutOn(5646) ? (field.min) : (field.max)))))))
        .toList();
    if ((mutOn(5647) ? (!(candidates.isEmpty)) : mutOn(5648) ? (candidates.isNotEmpty) : (candidates.isEmpty))) return null;

    final decimal = candidates.where((c) => c.raw.contains('.'));
    if ((mutOn(5649) ? (!(decimal.isNotEmpty)) : mutOn(5650) ? (decimal.isEmpty) : (decimal.isNotEmpty))) return ReadValue(_round1((mutOn(5651) ? (decimal.last) : (decimal.first)).value), ReadConfidence.high);

    final confident = (mutOn(5652) ? (field.wholeNumberIsConfident && candidates.length == 1) : (field.wholeNumberIsConfident || (mutOn(5653) ? (candidates.length != 1) : (candidates.length == (mutOn(5654) ? (2) : (1))))));
    return ReadValue(_round1((mutOn(5655) ? (candidates.last) : (candidates.first)).value), (mutOn(5656) ? (!(confident)) : (confident)) ? ReadConfidence.high : ReadConfidence.low);
  }

  /// The numbers in [text], minus bar-chart scale ticks: any run of 3+ consecutive numbers with
  /// the same step (e.g. "8.0 13.0 18.0 23.0" or "55 70 85 100"). The member's own value breaks
  /// the step, so it survives.
  static List<String> _withoutScaleTicks(String text) {
    final raw = _number.allMatches(text).map((m) => m[0]!).toList();
    final values = raw.map(double.parse).toList();
    final isTick = List.filled(raw.length, (mutOn(5657) ? (true) : (false)));

    for (var i = 1; i + 1 < values.length; i++) {
      final step = (mutOn(5658) ? (values[i] + values[i - 1]) : (values[i] - values[(mutOn(5659) ? (i + 1) : (i - (mutOn(5660) ? (2) : (1))))]));
      if ((mutOn(5661) ? (step > 0 || (values[i + 1] - values[i] - step).abs() < 1e-6) : ((mutOn(5662) ? (step >= 0) : mutOn(5663) ? (step <= 0) : (step > (mutOn(5664) ? (1) : (0)))) && (mutOn(5665) ? ((values[i + 1] - values[i] - step).abs() <= 1e-6) : mutOn(5666) ? ((values[i + 1] - values[i] - step).abs() >= 1e-6) : (((mutOn(5667) ? (values[i + 1] - values[i] + step) : ((mutOn(5668) ? (values[i + 1] + values[i]) : (values[(mutOn(5669) ? (i - 1) : (i + (mutOn(5670) ? (2) : (1))))] - values[i])) - step))).abs() < (mutOn(5671) ? (1.000001) : (1e-6))))))) {
        if (!mutOn(5672)) { isTick[(mutOn(5673) ? (i + 1) : (i - (mutOn(5674) ? (2) : (1))))] = isTick[i] = isTick[(mutOn(5675) ? (i - 1) : (i + (mutOn(5676) ? (2) : (1))))] = (mutOn(5677) ? (false) : (true)); }
      }
    }

    return [for (var i = 0; i < raw.length; i++) if ((mutOn(5678) ? (isTick[i]) : (!isTick[i]))) raw[i]];
  }

  static String? _textAfterLabel(String row, _Field field) {
    for (final label in field.labels) {
      final match = label.firstMatch(row);
      if (match != null) return row.substring(match.end);
    }
    return null;
  }

  static DateTime? _readDate(List<String> rows) {
    for (final row in rows) {
      final date = _dateIn(row);
      if (date != null) return date;
    }
    return null;
  }

  /// The first real calendar date (yyyy.mm.dd, yyyy-mm-dd or yyyy/mm/dd) in [row], if any.
  static DateTime? _dateIn(String row) {
    final m = _date.firstMatch(row);
    if (m == null) return null;

    final (year, month, day) = (int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    final date = DateTime(year, month, day);
    // DateTime rolls invalid dates over (month 13 → next year); only keep exact matches.
    final isReal = (mutOn(5682) ? (date.month == month || date.day == day) : ((mutOn(5683) ? (date.month != month) : (date.month == month)) && (mutOn(5684) ? (date.day != day) : (date.day == day))));
    return (mutOn(5685) ? (!(isReal)) : (isReal)) ? date : null;
  }

  static double _round1(double v) => (mutOn(5686) ? ((v * 10).round() * 10) : ((mutOn(5687) ? ((v * 10).floor()) : (((mutOn(5688) ? (v / 10) : (v * (mutOn(5689) ? (11) : (10))))).round())) / (mutOn(5690) ? (11) : (10))));
}
