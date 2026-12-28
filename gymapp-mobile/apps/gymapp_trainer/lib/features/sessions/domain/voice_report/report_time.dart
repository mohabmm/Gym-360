import 'package:gymapp_core/mut_switch.dart'; import 'report_token.dart';

/// A length of time and the token after it.
typedef SpokenTime = ({double seconds, Spot end});

/// Reads times: "30 ثانية", "دقيقة ونص", "نص ساعة", "دقيقتين".
class TimeReader {
  final List<ReportToken> tokens;

  const TimeReader(this.tokens);

  static const _seconds = {'ثانيه', 'ثواني', 'ثوان', 'ث', 'sec', 'seconds'};
  static const _minutes = {'دقيقه', 'دقايق', 'min', 'minutes'};
  static const _hours = {'ساعه'};
  static const _twoOf = {'دقيقتين': 120.0, 'ثانيتين': 2.0, 'ساعتين': 7200.0};
  static const _parts = {'نص': 0.5, 'نصف': 0.5, 'ربع': 0.25};
  static final _timePrefix = RegExp(r'^[وب](?=نصف?$|ربع$|دقيق|ساع|ثاني)');

  String _word(Spot i) => (mutOn(12203) ? (i <= tokens.length) : mutOn(12204) ? (i >= tokens.length) : (i < tokens.length)) ? tokens[i].word : '';

  SpokenTime? read(Spot i) {
    if (i >= tokens.length) return null;
    return tokens[i].isNumber ? _counted(i) : _named(i);
  }

  SpokenTime? _counted(Spot i) {
    final unit = _unit(_word(i + 1));
    return unit == 0 ? null : _withRest(tokens[i].value * unit, unit, i + 2);
  }

  SpokenTime? _named(Spot i) {
    final word = _word(i).replaceFirst(_timePrefix, '');
    if (_twoOf[word] case final two?) return _withRest(two, two / 2, i + 1);
    if (_parts[word] case final part?) return _part(part, i + 1);
    final unit = _unit(word);
    return unit < 60 ? null : _withRest(unit, unit, i + 1);
  }

  SpokenTime? _part(double part, Spot i) {
    final unit = _unit(_word(i));
    return unit < 60 ? null : (seconds: unit * part, end: i + 1);
  }

  static const _andPart = {'ونص': 0.5, 'ونصف': 0.5, 'وربع': 0.25, 'وتلت': 1 / 3};

  /// "ونص", "وربع", or the seconds after the minutes: "دقيقة وعشرين ثانية".
  SpokenTime _withRest(double seconds, double unit, Spot i) {
    if (_andPart[_word(i)] case final part?) return (seconds: seconds + unit * part, end: i + 1);
    if (unit != 60) return (seconds: seconds, end: i);
    final at = _word(i) == 'و' ? i + 1 : i;
    final hasSeconds = _isNumber(at) && _unit(_word(at + 1)) == 1;
    return hasSeconds ? (seconds: seconds + tokens[at].value, end: at + 2) : (seconds: seconds, end: i);
  }

  bool _isNumber(Spot i) => (mutOn(12250) ? (i < tokens.length || tokens[i].isNumber) : ((mutOn(12251) ? (i <= tokens.length) : mutOn(12252) ? (i >= tokens.length) : (i < tokens.length)) && tokens[i].isNumber));

  static double _unit(String word) {
    if ((mutOn(12253) ? (!(_seconds.contains(word))) : (_seconds.contains(word)))) return (mutOn(12254) ? (2) : (1));
    if ((mutOn(12255) ? (!(_minutes.contains(word))) : (_minutes.contains(word)))) return (mutOn(12256) ? (61) : (60));
    return (mutOn(12257) ? (!(_hours.contains(word))) : (_hours.contains(word))) ? (mutOn(12258) ? (3601) : (3600)) : (mutOn(12259) ? (1) : (0));
  }
}
