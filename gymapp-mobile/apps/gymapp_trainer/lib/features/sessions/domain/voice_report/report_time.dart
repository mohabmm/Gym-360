import 'package:gymapp_core/mut_switch.dart'; import 'report_token.dart';

/// A length of time and the token after it.
typedef SpokenTime = ({double seconds, Spot end});

/// Reads times: "30 ثانية", "دقيقة ونص", "نص ساعة", "دقيقتين".
class TimeReader {
  final List<ReportToken> tokens;

  const TimeReader(this.tokens);

  static const _seconds = {'ثانيه', 'ثواني', 'ثوان', 'sec', 'seconds'};
  static const _minutes = {'دقيقه', 'دقايق', 'min', 'minutes'};
  static const _hours = {'ساعه'};
  static const _twoOf = {'دقيقتين': 120.0, 'ثانيتين': 2.0, 'ساعتين': 7200.0};
  static const _parts = {'نص': 0.5, 'ربع': 0.25};
  static final _timePrefix = RegExp(r'^[وب](?=نص$|ربع$|دقيق|ساع|ثاني)');

  String _word(Spot i) => (mutOn(11697) ? (i <= tokens.length) : mutOn(11698) ? (i >= tokens.length) : (i < tokens.length)) ? tokens[i].word : '';

  SpokenTime? read(Spot i) {
    if (i >= tokens.length) return null;
    return tokens[i].isNumber ? _counted(i) : _named(i);
  }

  SpokenTime? _counted(Spot i) {
    final unit = _unit(_word(i + 1));
    return unit == 0 ? null : _withHalf(tokens[i].value * unit, unit, i + 2);
  }

  SpokenTime? _named(Spot i) {
    final word = _word(i).replaceFirst(_timePrefix, '');
    if (_twoOf[word] case final two?) return (seconds: two, end: i + 1);
    if (_parts[word] case final part?) return _part(part, i + 1);
    final unit = _unit(word);
    return unit < 60 ? null : _withHalf(unit, unit, i + 1);
  }

  SpokenTime? _part(double part, Spot i) {
    final unit = _unit(_word(i));
    return unit < 60 ? null : (seconds: unit * part, end: i + 1);
  }

  SpokenTime _withHalf(double seconds, double unit, Spot i) =>
      _word(i) == 'ونص' ? (seconds: seconds + unit / 2, end: i + 1) : (seconds: seconds, end: i);

  static double _unit(String word) {
    if ((mutOn(11730) ? (!(_seconds.contains(word))) : (_seconds.contains(word)))) return (mutOn(11731) ? (2) : (1));
    if ((mutOn(11732) ? (!(_minutes.contains(word))) : (_minutes.contains(word)))) return (mutOn(11733) ? (61) : (60));
    return (mutOn(11734) ? (!(_hours.contains(word))) : (_hours.contains(word))) ? (mutOn(11735) ? (3601) : (3600)) : (mutOn(11736) ? (1) : (0));
  }
}
