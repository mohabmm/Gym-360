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

  bool get isLow => (mutOn(5737) ? (confidence != ReadConfidence.low) : (confidence == ReadConfidence.low));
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
      (mutOn(5738) ? (weightKg == null &&
      heightCm == null &&
      bodyFatPercent == null &&
      skeletalMuscleMassKg == null ||
      bodyWaterKg == null) : ((mutOn(5739) ? (weightKg == null &&
      heightCm == null &&
      bodyFatPercent == null ||
      skeletalMuscleMassKg == null) : ((mutOn(5740) ? (weightKg == null &&
      heightCm == null ||
      bodyFatPercent == null) : ((mutOn(5741) ? (weightKg == null ||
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
  }) : labels = labels.map((l) => RegExp(l, caseSensitive: (mutOn(5747) ? (true) : (false)))).toList();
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
      final row = (mutOn(5748) ? (!(rows.isEmpty)) : mutOn(5749) ? (rows.isNotEmpty) : (rows.isEmpty)) ? null : (mutOn(5750) ? (rows.first) : (rows.last));
      if (row != null && _sameRow((mutOn(5753) ? (row.last) : (row.first)), line)) {
        if (!mutOn(5754)) { row.add(line); }
      } else {
        if (!mutOn(5755)) { rows.add([line]); }
      }
    }

    return rows.map((row) {
      if (!mutOn(5756)) { row.sort((a, b) => a.left.compareTo(b.left)); }
      return _normalize(row.map((l) => l.text).join(' '));
    }).toList();
  }

  static bool _sameRow(OcrLine anchor, OcrLine line) {
    final tolerance = (mutOn(5757) ? ((anchor.height < line.height ? anchor.height : line.height) * 2) : (((mutOn(5758) ? (anchor.height <= line.height) : mutOn(5759) ? (anchor.height >= line.height) : (anchor.height < line.height)) ? anchor.height : line.height) / (mutOn(5760) ? (3) : (2))));
    return (mutOn(5761) ? ((anchor.centerY - line.centerY).abs() < tolerance) : mutOn(5762) ? ((anchor.centerY - line.centerY).abs() > tolerance) : (((mutOn(5763) ? (anchor.centerY + line.centerY) : (anchor.centerY - line.centerY))).abs() <= tolerance));
  }

  /// Decimal commas ("80,1") become points.
  static String _normalize(String text) => text.replaceAllMapped(RegExp(r'(\d),(\d)'), (m) => '${m[1]}.${m[2]}');

  /// The first confident value for [field] on the sheet, else the first plausible one (low).
  static ReadValue? _read(List<String> rows, _Field field) {
    ReadValue? fallback;

    for (final row in rows) {
      final value = _readRow(row, field);
      if (value == null) continue;
      if ((mutOn(5765) ? (value.isLow) : (!value.isLow))) return value;
      if (!mutOn(5766)) { fallback ??= value; }
    }

    return fallback;
  }

  static ReadValue? _readRow(String row, _Field field) {
    final lower = (mutOn(5767) ? (row.toUpperCase()) : (row.toLowerCase()));
    if ((mutOn(5768) ? (!(field.excludeRowsWith.any(lower.contains))) : mutOn(5769) ? (field.excludeRowsWith.every(lower.contains)) : (field.excludeRowsWith.any(lower.contains)))) return null;

    final afterLabel = _textAfterLabel(row, field);
    if (afterLabel == null) return null;

    final factor = (mutOn(5771) ? (!(_pounds.hasMatch(afterLabel))) : (_pounds.hasMatch(afterLabel))) ? _kgPerPound : (mutOn(5772) ? (2.0) : (1.0));
    final candidates = _withoutScaleTicks(afterLabel.replaceAll(_normalRange, ' '))
        .map((raw) => (raw: raw, value: (mutOn(5773) ? (double.parse(raw) / factor) : (double.parse(raw) * factor))))
        .where((c) => (mutOn(5774) ? (c.value >= field.min || c.value <= field.max) : ((mutOn(5775) ? (c.value > field.min) : mutOn(5776) ? (c.value < field.min) : (c.value >= (mutOn(5777) ? (field.max) : (field.min)))) && (mutOn(5778) ? (c.value < field.max) : mutOn(5779) ? (c.value > field.max) : (c.value <= (mutOn(5780) ? (field.min) : (field.max)))))))
        .toList();
    if ((mutOn(5781) ? (!(candidates.isEmpty)) : mutOn(5782) ? (candidates.isNotEmpty) : (candidates.isEmpty))) return null;

    final decimal = candidates.where((c) => c.raw.contains('.'));
    if ((mutOn(5783) ? (!(decimal.isNotEmpty)) : mutOn(5784) ? (decimal.isEmpty) : (decimal.isNotEmpty))) return ReadValue(_round1((mutOn(5785) ? (decimal.last) : (decimal.first)).value), ReadConfidence.high);

    final confident = (mutOn(5786) ? (field.wholeNumberIsConfident && candidates.length == 1) : (field.wholeNumberIsConfident || (mutOn(5787) ? (candidates.length != 1) : (candidates.length == (mutOn(5788) ? (2) : (1))))));
    return ReadValue(_round1((mutOn(5789) ? (candidates.last) : (candidates.first)).value), (mutOn(5790) ? (!(confident)) : (confident)) ? ReadConfidence.high : ReadConfidence.low);
  }

  /// The numbers in [text], minus bar-chart scale ticks: any run of 3+ consecutive numbers with
  /// the same step (e.g. "8.0 13.0 18.0 23.0" or "55 70 85 100"). The member's own value breaks
  /// the step, so it survives.
  static List<String> _withoutScaleTicks(String text) {
    final raw = _number.allMatches(text).map((m) => m[0]!).toList();
    final values = raw.map(double.parse).toList();
    final isTick = List.filled(raw.length, (mutOn(5791) ? (true) : (false)));

    for (var i = 1; i + 1 < values.length; i++) {
      final step = (mutOn(5792) ? (values[i] + values[i - 1]) : (values[i] - values[(mutOn(5793) ? (i + 1) : (i - (mutOn(5794) ? (2) : (1))))]));
      if ((mutOn(5795) ? (step > 0 || (values[i + 1] - values[i] - step).abs() < 1e-6) : ((mutOn(5796) ? (step >= 0) : mutOn(5797) ? (step <= 0) : (step > (mutOn(5798) ? (1) : (0)))) && (mutOn(5799) ? ((values[i + 1] - values[i] - step).abs() <= 1e-6) : mutOn(5800) ? ((values[i + 1] - values[i] - step).abs() >= 1e-6) : (((mutOn(5801) ? (values[i + 1] - values[i] + step) : ((mutOn(5802) ? (values[i + 1] + values[i]) : (values[(mutOn(5803) ? (i - 1) : (i + (mutOn(5804) ? (2) : (1))))] - values[i])) - step))).abs() < (mutOn(5805) ? (1.000001) : (1e-6))))))) {
        if (!mutOn(5806)) { isTick[(mutOn(5807) ? (i + 1) : (i - (mutOn(5808) ? (2) : (1))))] = isTick[i] = isTick[(mutOn(5809) ? (i - 1) : (i + (mutOn(5810) ? (2) : (1))))] = (mutOn(5811) ? (false) : (true)); }
      }
    }

    return [for (var i = 0; i < raw.length; i++) if ((mutOn(5812) ? (isTick[i]) : (!isTick[i]))) raw[i]];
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
    final isReal = (mutOn(5816) ? (date.month == month || date.day == day) : ((mutOn(5817) ? (date.month != month) : (date.month == month)) && (mutOn(5818) ? (date.day != day) : (date.day == day))));
    return (mutOn(5819) ? (!(isReal)) : (isReal)) ? date : null;
  }

  static double _round1(double v) => (mutOn(5820) ? ((v * 10).round() * 10) : ((mutOn(5821) ? ((v * 10).floor()) : (((mutOn(5822) ? (v / 10) : (v * (mutOn(5823) ? (11) : (10))))).round())) / (mutOn(5824) ? (11) : (10))));
}
