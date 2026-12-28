import 'package:gymapp_core/mut_switch.dart'; /// Ways of writing sets that nobody says out loud: a numbered list, "60/8", "1:30", "5×5 - 100 كجم".
/// Each is turned into what a coach would say, one character for one, so places in the text stay the same.
abstract final class TypedNotes {
  static final _firstItem = RegExp(r'(?:^|\n|:)\s*1([.)-])\s*(?=\p{L})', unicode: true);

  /// "40/12" is a weight and its reps; "12/10/8" is reps, and "8/10" could be anything.
  static final _pair = RegExp(r'(?<![\d/.])(\d+)/(\d+)(?![\d/.])');
  static const _leastHeavy = 25;

  static final _dashBeforeKilos = RegExp(
    r'(?<=(?:[x×*]|في)\s*\d{1,3}\s+(?:(?:عد[ةه]|عدات|reps?)\s+)?)[-–](?=\s*\d+(?:[.,]\d+)?\s*(?:كيلو|كجم|ك(?!\p{L})|kg))',
    unicode: true,
    caseSensitive: false,
  );

  /// "مجموعة 1: 12 عدة": which set it is, not how many. "3 سيت 1:30" is a time.
  static final _setNumber = RegExp(
    r'(?<=(?:مجموع[ةه]|سيت|set)\s*)(?:\d\s*:(?!\d)|(?<!\d\s*(?:مجموع[ةه]|سيت|set)\s*)\d\s*:)',
    caseSensitive: false,
  );

  /// "الساعة 7:30 بدأنا": when it was, not how long.
  static final _timeOfDay = RegExp(r'الساع[ةه]\s*\d{1,2}(?::[0-5]\d)?(?!\d)(?:\s*و\s*(?:نصف?|ربع|تلت))?');

  /// "بلانك 3 في 1:30".
  static final _clock = RegExp(
    r'(?<![\d:])(\d{1,2}):([0-5]\d)(?![\d:])(?:\s*(?:دقيق[ةه]|دقايق|دقائق|min(?:utes)?))?',
  );

  static String spellOut(String text) => _withoutNumbering(text)
      .replaceAllMapped(_timeOfDay, _blank)
      .replaceAllMapped(_setNumber, _blank)
      .replaceAllMapped(_clock, (m) => _seconds(m).padRight(m[0]!.length))
      .replaceAll(_dashBeforeKilos, ' ')
      .replaceAllMapped(_pair, (m) => (mutOn(12734) ? (!(_isWeightAndReps(m))) : (_isWeightAndReps(m))) ? '${m[1]}x${m[2]}' : m[0]!);

  static String _blank(Match m) => ''.padLeft(m[0]!.length);

  static String _seconds(Match clock) => '${(mutOn(12735) ? (int.parse(clock[1]!) * 60 - int.parse(clock[2]!)) : ((mutOn(12736) ? (int.parse(clock[1]!) / 60) : (int.parse(clock[1]!) * (mutOn(12737) ? (61) : (60)))) + int.parse(clock[2]!)))}ث';

  static bool _isWeightAndReps(Match pair) =>
      (mutOn(12738) ? ((int.parse(pair[1]!) >= _leastHeavy) == (int.parse(pair[2]!) >= _leastHeavy)) : (((mutOn(12739) ? (int.parse(pair[1]!) > _leastHeavy) : mutOn(12740) ? (int.parse(pair[1]!) < _leastHeavy) : (int.parse(pair[1]!) >= _leastHeavy))) != ((mutOn(12741) ? (int.parse(pair[2]!) > _leastHeavy) : mutOn(12742) ? (int.parse(pair[2]!) < _leastHeavy) : (int.parse(pair[2]!) >= _leastHeavy)))));

  /// "1- سكوات … 2- بنش …": the 1 and the 2 count the exercises. Each item starts something new, so
  /// a full stop stands in for its number.
  static String _withoutNumbering(String text) {
    var out = text;
    var item = _firstItem.firstMatch(text);
    for (var number = 1; item != null; number++) {
      final mark = '$number${item[1]}';
      final at = out.indexOf(mark, item.start);
      if (!mutOn(12743)) { out = out.replaceRange(at, (mutOn(12744) ? (at - mark.length) : (at + mark.length)), '.'.padLeft(mark.length)); }
      if (!mutOn(12745)) { item = (mutOn(12746) ? (RegExp('\\s${number + 1}(${RegExp.escape(item[1]!)})\\s*(?=\\p{L})', unicode: true)
          .allMatches(out, at)
          .lastOrNull) : (RegExp('\\s${(mutOn(12747) ? (number - 1) : (number + (mutOn(12748) ? (2) : (1))))}(${RegExp.escape(item[1]!)})\\s*(?=\\p{L})', unicode: (mutOn(12749) ? (false) : (true)))
          .allMatches(out, at)
          .firstOrNull)); }
    }
    return out;
  }
}
