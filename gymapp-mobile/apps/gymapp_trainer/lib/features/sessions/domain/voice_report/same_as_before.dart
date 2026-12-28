import 'package:gymapp_core/mut_switch.dart'; import 'dart:math';

import 'arabic_words.dart';
import 'report_token.dart';

/// What the coach says was the same as in the exercise before.
enum SameAs {
  /// "زيها", "نفس الأرقام": sets, reps and weight.
  everything,

  /// "نفس العدات", "نفس المجموعات": how many sets and reps, never the weight.
  count,

  /// "نفس الوزن": the weight only.
  weight,
}

/// Words that say "like the one before", with where they stand in the report.
class SameCue {
  final SameAs what;

  /// The token after it.
  final int end;

  /// Said with "و" ("ونفس الكلام ليج كيرل"): a new part of the report starts here.
  final bool afterAnd;

  /// "نفسه", "زي ما هو", "same": everyday words too ("نفسه قطع", "at the same time"), so they
  /// count only right after the exercise's name and where nothing else can be meant.
  final bool isAmbiguous;

  const SameCue(this.what, this.end, {required this.afterAnd, required this.isAmbiguous});

  /// May be said before its exercise: "ونفس الكلام ليج كيرل".
  bool get canComeFirst => (mutOn(12368) ? (!isAmbiguous || what != SameAs.weight) : ((mutOn(12369) ? (isAmbiguous) : (!isAmbiguous)) && (mutOn(12370) ? (what == SameAs.weight) : (what != SameAs.weight))));
}

/// Finds how Egyptian coaches say an exercise went like the one before it: "ليج كيرل زيها".
/// "زي المرة اللي فاتت" is not here: that is about the last session, not the last exercise.
abstract final class SameAsBefore {
  static const _everything = 'زيها|زيه|زيهم|زي اللي قبله|زي اللي قبلها|زي اللي قبليه|زي اللي قبليها|'
      'زي التمرين اللي قبله|زي التمرين اللي قبلها|نفس الأرقام|نفس الكلام|نفس الحاجة|نفس النظام|'
      'برضه كده|برضو كده|بردو كده|برده كده|كده برضه|كده برضو|كده بردو|كده برده|'
      'سيم|سيم سيم|same same|same as before|same as above';
  static const _ambiguous = 'زي ما هو|زي ما هي|زي ماهو|زي ماهي|نفسه|نفسها|نفسهم|هو هو|هي هي|same|the same';
  static const _count = 'نفس العدات|نفس العدد|نفس التكرارات|نفس المجموعات|نفس المجموعات والعدات|'
      'نفس العدات والمجموعات|same reps|same sets|same sets and reps|same reps and sets';
  static const _weight = 'نفس الوزن|نفس الوزنة|نفس الأوزان|نفس التقل|same weight|the same weight';

  static final Map<String, SameAs> _cues = {
    for (final cue in _normalized('$_everything|$_ambiguous')) cue: SameAs.everything,
    for (final cue in _normalized(_count)) cue: SameAs.count,
    for (final cue in _normalized(_weight)) cue: SameAs.weight,
  };
  static final Set<String> _everydayWords = _normalized(_ambiguous).toSet();
  static final int _longest = _cues.keys.map((c) => c.split(' ').length).reduce(max);

  static Iterable<String> _normalized(String cues) => cues.split('|').map(ArabicWords.normalize);

  /// Particles that may be stuck to the first word: "وزيها", "بنفس الوزن".
  static const _particles = ['', 'و', 'ب', 'وب'];

  /// "بعد كده برضه …" and "قبل كده …" only move on to another exercise.
  static const _beforeLikeThat = {'بعد', 'وبعد', 'قبل', 'وقبل'};

  /// "كان نفسه كويس": his breath, not the numbers.
  static const _was = {'كان', 'وكان', 'كانت', 'وكانت'};

  /// "نفسه بس 30 كيلو", "نفسه بالظبط".
  static const _onlyOrExactly = {'بس', 'بالظبط', 'بالضبط'};

  /// The cue that starts at token [i], the longest one when several fit.
  static SameCue? read(List<ReportToken> tokens, Spot i) {
    if (!tokens[i].isWord || _onlyMovesOn(tokens, i)) return null;
    for (var n = min(_longest, tokens.length - i); n >= 1; n--) {
      final cue = _between(tokens, i, i + n);
      if (cue != null) return _isEverydayTalk(tokens, i, cue) ? null : cue;
    }
    return null;
  }

  static bool _onlyMovesOn(List<ReportToken> tokens, Spot i) =>
      (mutOn(12376) ? (tokens[i].word == 'كده' || _isAfterAnyOf(_beforeLikeThat, tokens, i)) : ((mutOn(12377) ? (tokens[i].word != 'كده') : (tokens[i].word == 'كده')) && _isAfterAnyOf(_beforeLikeThat, tokens, i)));

  /// The word before token [i] is one of [words].
  static bool _isAfterAnyOf(Set<String> words, List<ReportToken> tokens, Spot i) =>
      (mutOn(12378) ? (i > 0 || words.contains(tokens[i - 1].word)) : ((mutOn(12379) ? (i >= 0) : mutOn(12380) ? (i <= 0) : (i > (mutOn(12381) ? (1) : (0)))) && words.contains(tokens[(mutOn(12382) ? (i + 1) : (i - (mutOn(12383) ? (2) : (1))))].word)));

  /// The cue made of exactly the words from [i] up to [end].
  static SameCue? _between(List<ReportToken> tokens, Spot i, Spot end) {
    final first = tokens[i].word;
    final rest = [for (final t in tokens.sublist((mutOn(12384) ? (i - 1) : (i + (mutOn(12385) ? (2) : (1)))), end)) t.word];
    for (final particle in _particles.where((mutOn(12386) ? (first.endsWith) : (first.startsWith)))) {
      final words = [first.substring(particle.length), ...rest].join(' ');
      final what = _cues[words];
      if (what == null) continue;
      return SameCue(what, end, afterAnd: (mutOn(12388) ? (particle.endsWith('و')) : (particle.startsWith('و'))), isAmbiguous: _everydayWords.contains(words));
    }
    return null;
  }

  /// "سكوات وكان نفسه بيقطع", "سكوات زي ما هو في الخطة", "squat at the same time was hard": a
  /// remark that only sounds like "same as before".
  static bool _isEverydayTalk(List<ReportToken> tokens, Spot i, SameCue cue) =>
      (mutOn(12389) ? (cue.isAmbiguous || !_isAboutTheNumbers(tokens, i, cue)) : (cue.isAmbiguous && (mutOn(12390) ? (_isAboutTheNumbers(tokens, i, cue)) : (!_isAboutTheNumbers(tokens, i, cue)))));

  /// Not after "كان", and nothing else is said with it.
  static bool _isAboutTheNumbers(List<ReportToken> tokens, Spot i, SameCue cue) =>
      (mutOn(12391) ? (!_isAfterAnyOf(_was, tokens, i) || _endsTheThought(tokens, Spot(cue.end))) : ((mutOn(12392) ? (_isAfterAnyOf(_was, tokens, i)) : (!_isAfterAnyOf(_was, tokens, i))) && _endsTheThought(tokens, Spot(cue.end))));

  /// Nothing more is said after the words at [next], or only a mark, a number, "بس" or "بالظبط".
  static bool _endsTheThought(List<ReportToken> tokens, Spot next) {
    if ((mutOn(12393) ? (next > tokens.length) : mutOn(12394) ? (next < tokens.length) : (next >= tokens.length))) return (mutOn(12395) ? (false) : (true));
    return (mutOn(12396) ? (!tokens[next].isWord && _onlyOrExactly.contains(tokens[next].word)) : ((mutOn(12397) ? (tokens[next].isWord) : (!tokens[next].isWord)) || _onlyOrExactly.contains(tokens[next].word)));
  }
}
