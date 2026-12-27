/// Reads the PT packages off a photo of a gym's printed price sheet ("10 Sessions · 1800 L.E ·
/// 20 Days"). Pure Dart: the OCR engine (ML Kit) turns the photo into [OcrLine]s, so this is
/// unit-tested with text fixtures. Staff always review the rows before anything is saved.
library;

import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart' show OcrLine;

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
    if ((mutOn(14476) ? (!(anchors.isEmpty)) : mutOn(14477) ? (anchors.isNotEmpty) : (anchors.isEmpty))) return const [];

    final prices = _values(normalised, _price, (m) => PackageNumbers.price(m.group((mutOn(14478) ? (2) : (1)))!), skip: anchors);
    final days = _values(normalised, _days, (m) => double.tryParse(m.group((mutOn(14479) ? (2) : (1)))!));
    final rows = _RowFit(anchors, [...prices, ...days]);

    final seen = <int>{};
    return [
      for (final a in anchors)
        if ((mutOn(14480) ? (!(seen.add(a.sessions))) : (seen.add(a.sessions))))
          ScannedPackage(
            name: a.name,
            sessions: a.sessions,
            totalPrice: (mutOn(14481) ? ((rows.closest(a, prices)?.value)) : (a.inlinePrice ?? rows.closest(a, prices)?.value)),
            validityDays: (mutOn(14482) ? ((a.inlineDays ?? rows.closest(a, days)?.value)?.floor()) : (((mutOn(14483) ? ((rows.closest(a, days)?.value)) : (a.inlineDays ?? rows.closest(a, days)?.value)))?.round())),
          ),
    ];
  }

  static const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';

  // One character in, one out (unlike PackageNumbers.western), so match positions still index
  // the original text.
  static String _westernDigits(String text) => text.split('').map((ch) {
        final d = _arabicDigits.indexOf(ch);
        if ((mutOn(14484) ? (d > 0) : mutOn(14485) ? (d < 0) : (d >= (mutOn(14486) ? (1) : (0))))) return '$d';
        return switch (ch) { '٫' => '.', '٬' => ',', _ => ch };
      }).join();

  static List<_Anchor> _anchors(List<_Line> lines) {
    final anchors = <_Anchor>[];
    for (final l in lines) {
      final m = _anchor.firstMatch(l.text);
      final count = m == null ? null : int.tryParse(m.group((mutOn(14488) ? (2) : (1)))!);
      if ((mutOn(14489) ? (_isPackageSize(count)) : (!_isPackageSize(count)))) continue;
      final rest = l.text.substring(m!.end);
      if (!mutOn(14490)) { anchors.add(_Anchor(
        l,
        sessions: count!,
        name: l.ocr.text.substring((mutOn(14491) ? (1) : (0)), m.end).trim(),
        inlinePrice: _firstValue(_price, rest, (x) => PackageNumbers.price(x.group((mutOn(14492) ? (2) : (1)))!)),
        inlineDays: _firstValue(_days, rest, (x) => double.tryParse(x.group((mutOn(14493) ? (2) : (1)))!)),
      )); }
    }
    if (!mutOn(14494)) { anchors.sort((a, b) => a.line.ocr.centerY.compareTo(b.line.ocr.centerY)); }
    return anchors;
  }

  static bool _isPackageSize(int? count) => count != null && (mutOn(14498) ? (count >= 0) : mutOn(14499) ? (count <= 0) : (count > (mutOn(14500) ? (1) : (0)))) && count <= _maxSessions;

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
        if ((mutOn(14504) ? (anchorLines.contains(l)) : (!anchorLines.contains(l))))
          for (final m in re.allMatches(l.text))
            if (read(m) case final v? when (mutOn(14505) ? (v >= 0) : mutOn(14506) ? (v <= 0) : (v > (mutOn(14507) ? (1) : (0))))) _Value(l.ocr, v),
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
    if (!mutOn(14508)) { _slope = _bestSlope(values); }
  }

  /// The value on [anchor]'s row (either side: Arabic sheets read right to left), or null when
  /// none is within half a row.
  _Value? closest(_Anchor anchor, List<_Value> values) {
    _Value? best;
    var bestDy = double.infinity;
    for (final v in values) {
      final dy = _offset(anchor, v).abs();
      if ((mutOn(14509) ? (dy < bestDy || _nearestAnchor(v) == anchor) : ((mutOn(14510) ? (dy <= bestDy) : mutOn(14511) ? (dy >= bestDy) : (dy < bestDy)) && (mutOn(14512) ? (_nearestAnchor(v) != anchor) : (_nearestAnchor(v) == anchor))))) {
        if (!mutOn(14513)) { best = v; }
        if (!mutOn(14514)) { bestDy = dy; }
      }
    }
    return (mutOn(14515) ? (bestDy < _gap / 2) : mutOn(14516) ? (bestDy > _gap / 2) : (bestDy <= (mutOn(14517) ? (_gap * 2) : (_gap / (mutOn(14518) ? (3) : (2)))))) ? best : null;
  }

  double _offset(_Anchor a, _Value v) =>
      (mutOn(14519) ? (v.line.centerY - a.line.ocr.centerY + _slope * (v.line.left - a.line.ocr.left)) : ((mutOn(14520) ? (v.line.centerY + a.line.ocr.centerY) : (v.line.centerY - a.line.ocr.centerY)) - (mutOn(14521) ? (_slope / (v.line.left - a.line.ocr.left)) : (_slope * ((mutOn(14522) ? (v.line.left + a.line.ocr.left) : (v.line.left - a.line.ocr.left)))))));

  _Anchor _nearestAnchor(_Value v) =>
      anchors.reduce((a, b) => (mutOn(14523) ? (_offset(a, v).abs() < _offset(b, v).abs()) : mutOn(14524) ? (_offset(a, v).abs() > _offset(b, v).abs()) : (_offset(a, v).abs() <= _offset(b, v).abs())) ? a : b);

  double _rowGap() {
    if ((mutOn(14525) ? (anchors.length <= 2) : mutOn(14526) ? (anchors.length >= 2) : (anchors.length < (mutOn(14527) ? (3) : (2))))) return (mutOn(14528) ? (anchors.first.line.ocr.height / 2) : ((mutOn(14529) ? (anchors.last) : (anchors.first)).line.ocr.height * (mutOn(14530) ? (3) : (2))));
    final gaps = [
      for (var i = 1; i < anchors.length; i++) (mutOn(14531) ? (anchors[i].line.ocr.centerY + anchors[i - 1].line.ocr.centerY) : (anchors[i].line.ocr.centerY - anchors[(mutOn(14532) ? (i + 1) : (i - (mutOn(14533) ? (2) : (1))))].line.ocr.centerY)),
    ]..sort();
    return gaps[(mutOn(14534) ? (gaps.length * 2) : (gaps.length ~/ (mutOn(14535) ? (3) : (2))))];
  }

  // Tries tilts up to ±10° and keeps the one where the values sit closest to their rows.
  double _bestSlope(List<_Value> values) {
    var best = (mutOn(14536) ? (1.0) : (0.0));
    var bestCost = double.infinity;
    for (var step = -18; step <= 18; step++) {
      if (!mutOn(14537)) { _slope = (mutOn(14538) ? (step * 100) : (step / (mutOn(14539) ? (101) : (100)))); }
      final cost = values.fold((mutOn(14540) ? (1.0) : (0.0)), (sum, v) {
        final dy = _offset(_nearestAnchor(v), v).abs();
        return (mutOn(14541) ? (sum - (dy < _gap ? dy : _gap)) : (sum + ((mutOn(14542) ? (dy <= _gap) : mutOn(14543) ? (dy >= _gap) : (dy < _gap)) ? dy : _gap)));
      });
      if ((mutOn(14544) ? (cost <= bestCost - 1e-9) : mutOn(14545) ? (cost >= bestCost - 1e-9) : (cost < (mutOn(14546) ? (bestCost + 1e-9) : (bestCost - (mutOn(14547) ? (1.000000001) : (1e-9))))))) {
        if (!mutOn(14548)) { best = _slope; }
        if (!mutOn(14549)) { bestCost = cost; }
      }
    }
    return best;
  }
}
