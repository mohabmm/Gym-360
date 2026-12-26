import 'dart:math';

import 'arabic_words.dart';
import 'report_token.dart';

/// What the coach says was the same as in the exercise before.
enum SameAs {
  /// "زيها", "نفس الأرقام": sets, reps and weight.
  everything,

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

  const SameCue(this.what, this.end, {required this.afterAnd});
}

/// Finds how Egyptian coaches say an exercise went like the one before it: "ليج كيرل زيها".
/// "زي المرة اللي فاتت" is not here: that is about the last session, not the last exercise.
abstract final class SameAsBefore {
  static const _everything = 'زيها|زيه|زيهم|زي اللي قبله|زي اللي قبلها|زي اللي قبليه|زي اللي قبليها|'
      'زي التمرين اللي قبله|زي التمرين اللي قبلها|زي ما هو|زي ما هي|زي ماهو|زي ماهي|'
      'نفس الأرقام|نفس الكلام|نفس العدات|نفس المجموعات|نفس الحاجة|نفس النظام|نفس العدد|نفس التكرارات|'
      'نفسه|نفسها|نفسهم|برضه كده|برضو كده|بردو كده|برده كده|كده برضه|كده برضو|كده بردو|كده برده|'
      'هو هو|هي هي|سيم|سيم سيم|same|the same|same same|same as before|same as above';
  static const _weight = 'نفس الوزن|نفس الوزنة|نفس الأوزان|نفس التقل|same weight|the same weight';

  static final Map<String, SameAs> _cues = {
    for (final cue in _everything.split('|')) ArabicWords.normalize(cue): SameAs.everything,
    for (final cue in _weight.split('|')) ArabicWords.normalize(cue): SameAs.weight,
  };
  static final int _longest = _cues.keys.map((c) => c.split(' ').length).reduce(max);

  /// Particles that may be stuck to the first word: "وزيها", "بنفس الوزن".
  static const _particles = ['', 'و', 'ب', 'وب'];

  /// "بعد كده برضه …" and "قبل كده …" only move on to another exercise.
  static const _beforeLikeThat = {'بعد', 'وبعد', 'قبل', 'وقبل'};

  /// The cue that starts at token [i], the longest one when several fit.
  static SameCue? read(List<ReportToken> tokens, int i) {
    if (!tokens[i].isWord || _onlyMovesOn(tokens, i)) return null;
    for (var n = min(_longest, tokens.length - i); n >= 1; n--) {
      final cue = _ofLength(tokens, i, n);
      if (cue != null) return cue;
    }
    return null;
  }

  static bool _onlyMovesOn(List<ReportToken> tokens, int i) =>
      i > 0 && tokens[i].word == 'كده' && _beforeLikeThat.contains(tokens[i - 1].word);

  static SameCue? _ofLength(List<ReportToken> tokens, int i, int n) {
    final first = tokens[i].word;
    final rest = [for (final t in tokens.sublist(i + 1, i + n)) t.word];
    for (final particle in _particles.where(first.startsWith)) {
      final what = _cues[[first.substring(particle.length), ...rest].join(' ')];
      if (what != null) return SameCue(what, i + n, afterAnd: particle.startsWith('و'));
    }
    return null;
  }
}
