/// Reads the PT packages off a photo of a gym's printed price sheet ("10 Sessions · 1800 L.E ·
/// 20 Days"). Pure Dart: the OCR engine (ML Kit) turns the photo into [OcrLine]s, so this is
/// unit-tested with text fixtures. Staff always review the rows before anything is saved.
library;

import 'package:gymapp_core/gymapp_core.dart' show OcrLine;

import '../presentation/package_numbers.dart';

/// One package row read off the sheet. Price or validity is null when it couldn't be read.
class ScannedPackage {
  final String name;
  final int sessions;
  final double? totalPrice;
  final int? validityDays;

  const ScannedPackage({required this.name, required this.sessions, this.totalPrice, this.validityDays});
}

class PackageSheetParser {
  const PackageSheetParser();

  // "10 Sessions", "١٠ حصص": a count at the start of the line. "P.T sessions" (no count) is a
  // heading on the membership table, not a package.
  static final _anchor = RegExp(r'^\s*(\d{1,3})\s*(sessions?|sess?ions?|حصص|حصة|حصه)', caseSensitive: false);
  static final _price = RegExp(r'(\d[\d,.]*)\s*(l\s*\.?\s*e\b|egp|جنيه|ج\s*\.?\s*م)', caseSensitive: false);
  static final _days = RegExp(r'(\d{1,3})\s*(days?|يوم|ايام|أيام)', caseSensitive: false);

  /// The most a session pack holds; bigger "counts" are phone numbers or prices.
  static const _maxSessions = 200;

  List<ScannedPackage> parse(List<OcrLine> lines) {
    final normalised = [for (final l in lines) _Line(l, _westernDigits(l.text))];
    final anchors = _anchors(normalised);
    if (anchors.isEmpty) return const [];

    final prices = _values(normalised, _price, (m) => PackageNumbers.price(m.group(1)!), skip: anchors);
    final days = _values(normalised, _days, (m) => double.tryParse(m.group(1)!));
    final rows = _RowFit(anchors, [...prices, ...days]);

    return _withoutTwins([
      for (final a in anchors)
        ScannedPackage(
          name: a.name,
          sessions: a.sessions,
          totalPrice: a.inlinePrice ?? rows.closest(a, prices)?.value,
          validityDays: (a.inlineDays ?? rows.closest(a, days)?.value)?.round(),
        ),
    ]);
  }

  /// The same package read twice off one photo is one. Two prices for the same number of sessions are
  /// two packages (two coach levels, an offer): both are shown for the desk to name.
  static List<ScannedPackage> _withoutTwins(List<ScannedPackage> rows) {
    final kept = <ScannedPackage>[];
    for (final row in rows) {
      final twin = kept.any((k) => k.sessions == row.sessions && (row.totalPrice == null || k.totalPrice == row.totalPrice));
      if (!twin) kept.add(row);
    }
    return kept;
  }

  // One character in, one out (unlike PackageNumbers.western), so match positions still index
  // the original text.
  static String _westernDigits(String text) =>
      PackageNumbers.digits(text).replaceAll('٫', '.').replaceAll('٬', ',');

  static List<_Anchor> _anchors(List<_Line> lines) {
    final anchors = <_Anchor>[];
    for (final l in lines) {
      final m = _anchor.firstMatch(l.text);
      final count = m == null ? null : int.tryParse(m.group(1)!);
      if (!_isPackageSize(count)) continue;
      final rest = l.text.substring(m!.end);
      anchors.add(_Anchor(
        l,
        sessions: count!,
        name: l.ocr.text.substring(0, m.end).trim(),
        inlinePrice: _firstValue(_price, rest, (x) => PackageNumbers.price(x.group(1)!)),
        inlineDays: _firstValue(_days, rest, (x) => double.tryParse(x.group(1)!)),
      ));
    }
    anchors.sort((a, b) => a.line.ocr.centerY.compareTo(b.line.ocr.centerY));
    return anchors;
  }

  static bool _isPackageSize(int? count) => count != null && count > 0 && count <= _maxSessions;

  static double? _firstValue(RegExp re, String text, double? Function(RegExpMatch) read) {
    final m = re.firstMatch(text);
    return m == null ? null : read(m);
  }

  static List<_Value> _values(
    List<_Line> lines,
    RegExp re,
    double? Function(RegExpMatch) read, {
    List<_Anchor> skip = const [],
  }) {
    final anchorLines = {for (final a in skip) a.line};
    return [
      for (final l in lines)
        if (!anchorLines.contains(l))
          for (final m in re.allMatches(l.text))
            if (read(m) case final v? when v > 0) _Value(l.ocr, v),
    ];
  }
}

class _Line {
  final OcrLine ocr;
  final String text;
  const _Line(this.ocr, this.text);
}

class _Anchor {
  final _Line line;
  final int sessions;
  final String name;
  final double? inlinePrice;
  final double? inlineDays;

  const _Anchor(this.line, {required this.sessions, required this.name, this.inlinePrice, this.inlineDays});
}

class _Value {
  final OcrLine line;
  final double value;
  const _Value(this.line, this.value);
}

/// Matches values to package rows on a photo that may be tilted: finds the slope that lines the
/// values up best with the rows, then gives each row the closest value to its right.
class _RowFit {
  final List<_Anchor> anchors;
  late final double _gap = _rowGap();
  double _slope = 0;

  _RowFit(this.anchors, List<_Value> values) {
    _slope = _bestSlope(values);
  }

  /// The value on [anchor]'s row (either side: Arabic sheets read right to left), or null when
  /// none is within half a row.
  _Value? closest(_Anchor anchor, List<_Value> values) {
    _Value? best;
    var bestDy = double.infinity;
    for (final v in values) {
      final dy = _offset(anchor, v).abs();
      if (dy < bestDy && _nearestAnchor(v) == anchor) {
        best = v;
        bestDy = dy;
      }
    }
    return bestDy <= _gap / 2 ? best : null;
  }

  double _offset(_Anchor a, _Value v) =>
      v.line.centerY - a.line.ocr.centerY - _slope * (v.line.left - a.line.ocr.left);

  _Anchor _nearestAnchor(_Value v) =>
      anchors.reduce((a, b) => _offset(a, v).abs() <= _offset(b, v).abs() ? a : b);

  double _rowGap() {
    if (anchors.length < 2) return anchors.first.line.ocr.height * 2;
    final gaps = [
      for (var i = 1; i < anchors.length; i++) anchors[i].line.ocr.centerY - anchors[i - 1].line.ocr.centerY,
    ]..sort();
    return gaps[gaps.length ~/ 2];
  }

  // Tries tilts up to ±10° and keeps the one where the values sit closest to their rows.
  double _bestSlope(List<_Value> values) {
    var best = 0.0;
    var bestCost = double.infinity;
    for (var step = -18; step <= 18; step++) {
      _slope = step / 100;
      final cost = values.fold(0.0, (sum, v) {
        final dy = _offset(_nearestAnchor(v), v).abs();
        return sum + (dy < _gap ? dy : _gap);
      });
      if (cost < bestCost - 1e-9) {
        best = _slope;
        bestCost = cost;
      }
    }
    return best;
  }
}
