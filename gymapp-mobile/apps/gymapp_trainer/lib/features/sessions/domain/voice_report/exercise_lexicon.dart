import 'package:gymapp_core/mut_switch.dart'; import 'arabic_words.dart';

/// Part of an exercise's name as understood: the idea(s) behind one or more words ("بول داون" →
/// lat pulldown's "pulldown"), or an unknown word.
class SpokenPart {
  /// What the words mean; empty when unknown.
  final List<String> ideas;

  /// The words it came from: [from] inclusive, [to] exclusive.
  final int from;
  final int to;

  /// Read by spelling likeness ("لاط" for "لات"), so never fully sure.
  final bool isGuess;

  const SpokenPart(this.ideas, this.from, this.to, {this.isGuess = false});

  bool get isKnown => (mutOn(10566) ? (ideas.isEmpty) : (ideas.isNotEmpty));
}

/// How Egyptian coaches say exercise names: mostly English said in Arabic letters, some Arabic.
/// Each idea (an English word of the library's names) lists the ways it is written, including how
/// speech to text spells it ("باي سيفس" for biceps). Library names go through the same table, so
/// a report and a library name are compared idea by idea.
abstract final class ExerciseLexicon {
  static const _spoken = {
    'bench': 'بنش|بينش|بانش',
    'press': 'بريس|برس|بيرس|بريسس|ضغط',
    'bench press': 'بنشبريس|بنج بريس|بنش برس',
    'chest': 'تشيست|شيست|صدر',
    'back': 'باك|ظهر|ضهر|خلفي',
    'shoulder': 'شولدر|شولدرز|كتف|اكتاف|كتاف',
    'bicep': 'بايسبس|بايسبز|بايسيبس|باي سيبس|باي سيفس|باي سبس|باي|بايسيفس',
    'tricep': 'ترايسبس|ترايسيبس|تراي سيبس|تراي سيفس|تراي سبس|تراي|ترايسبز',
    'leg': 'ليج|رجل|ارجل|رجلين',
    'glute': 'جلوت|جلوتس|جلوتز|موخره',
    'core': 'بطن|كور|ابس',
    'cardio': 'كارديو|كارديوو',
    'incline': 'انكلاين|انكلين|انكلاينر|مايل|علوي|عالي',
    'decline': 'ديكلاين|ديكلين|سفلي',
    'dumbbell': 'دمبل|دمبلز|دامبل|دامبلز|دونبل|دنبل|دمبلين|دامبيل|دمبلات',
    'barbell': 'بار|باربل|باربيل|بربل',
    'fly': 'فلاي|فلايز|تفتيح|تفتيحه|فتح',
    'pullover': 'بول اوفر|بولوفر|بول اوفار',
    'cable': 'كيبل|كابل|كيبول|كيبلز',
    'crossover': 'كروس اوفر|كروسوفر|تقاطع|كروس',
    'machine': 'ماشين|ماكينه|مكنه|جهاز',
    'pec deck': 'بك ديك|بيك ديك|باترفلاي|بترفلاي|فراشه',
    'smith': 'سميث|سميس',
    'push up': 'بوش اب|بوش ابس|بوش ابز|بوشاب|تمرين ضغط|ضغط ارض',
    'dip': 'ديبس|ديب|ديبز|متوازي|غطس',
    'deadlift': 'ديدليفت|ديد ليفت|دد ليفت|ديدلفت|رفعه ميته|ديد لفت',
    'sumo': 'سومو',
    'romanian': 'رومانيان|رومانيه|روماني|رومنيان',
    'stiff': 'ستيف',
    'row': 'رو|روو|روينج|رووينج|تجديف|سحب',
    'lat pulldown': 'لات بول داون|لات بولداون|سحب عالي|لات بول|بولي عالي',
    'seated cable row': 'سحب ارضي|سيتد رو|سيتيد رو|بولي ارضي',
    'pulldown': 'بول داون|بولداون|بول دون',
    'lat': 'لات|لاتس',
    't bar': 'تي بار',
    'ez bar': 'بار متعرج|ايزي بار|زد بار',
    'bent over': 'بنت اوفر|مع انحناء',
    'shrug': 'شراجز|شرجز|شراج|هز اكتاف|ترابيس|شرقز',
    'wide': 'وايد|واسع|واسعه',
    'close': 'كلوز|ضيق|ضيقه',
    'grip': 'جريب|قبضه',
    'reverse': 'ريفيرس|ريفرس|معكوس|معكوسه|عكسي',
    'seated': 'سيتد|سيتيد|جالس|جالسا|قاعد',
    'standing': 'ستاندنج|واقف|واقفا',
    'hanging': 'هانجنج|معلق|معلقا|متعلق',
    'lying': 'لاينج|مستلقيا|نايم',
    'single arm': 'سنجل ارم|ذراع واحده|ايد واحده|دراع واحد|بذراع واحده',
    'single leg': 'سنجل ليج|رجل واحده|برجل واحده',
    'pull up': 'بول اب|بول ابس|بول ابز|عقله',
    'chin up': 'تشين اب|شين اب',
    'back extension': 'باك اكستنشن|تمديد ظهر',
    'hyperextension': 'هايبر اكستنشن|هايبر|هيبر',
    'kettlebell': 'كيتل بل|كيتلبل|كيتل بيل|كتل بل',
    'bodyweight': 'وزن جسم|وزن جسمه|وزن جسمها',
    'swing': 'سوينج|ارجحه',
    'overhead': 'اوفر هيد|اوفرهيد|فوق راس',
    'military': 'ميليتري|عسكري',
    'arnold': 'ارنولد',
    'lateral raise': 'لاترال ريز|ليترال ريز|لاتيرال ريز|رفرفه جانبي|رفرفه|رفع جانبي|لاترال|ليترال',
    'front raise': 'فرونت ريز|رفرفه امامي|رفع امامي',
    'raise': 'ريز|رايز|رفع',
    'front': 'فرونت|امامي',
    'rear delt': 'رير ديلت|رير دلت|كتف خلفي|خلفي كتف',
    'face pull': 'فيس بول|فيسبول|سحب وجه',
    'upright': 'ابرايت|عمودي',
    'curl': 'كيرل|كيرلز|كرل|تبادل|كيرلس|كيرول',
    'hammer': 'هامر|مطرقه|شاكوش|همر',
    'preacher': 'بريتشر|مسند|لاري',
    'concentration': 'كونسنتريشن',
    'spider': 'سبايدر|عنكبوت',
    'rope': 'روب|حبل',
    'pushdown': 'بوش داون|بوشداون|بوش دون',
    'extension': 'اكستنشن|اكستنشين|اكستينشن|تمديد',
    'skull crusher': 'سكل كراشر|سكال كراشر|سكول كراشر',
    'kickback': 'كيك باك|كيكباك|ركله خلفيه',
    'squat': 'سكوات|اسكوات|سكواد|اسكوت|سكوت|قرفصاء|سكواتس',
    'hack': 'هاك',
    'goblet': 'جوبلت|جوبليت|كاس',
    'bulgarian': 'بلغاري|بولجاريان|بلجاريان|بولغاري',
    'split': 'سبليت',
    'lunge': 'لانجز|لانج|لنجز|لانجيز|طعن|لونجز',
    'walking': 'ووكينج|متحرك|مشي',
    'step up': 'ستيب اب',
    'calf': 'كالف|سمانه|بطات',
    'hip thrust': 'هيب ثراست|هيب ترست|هيب ثرست|هيب تراست|دفع ورك',
    'bridge': 'بريدج|جسر',
    'abduction': 'ابداكشن|ابعاد ورك|فتح رجل',
    'adduction': 'اداكشن|ضم ورك|ضم رجل',
    'leg extension': 'ليج اكستنشن|رفرفه رجل|تمديد ارجل|رجل امامي',
    'leg curl': 'ليج كيرل|رجل خلفي|ثني ارجل',
    'leg raise': 'ليج ريز|رفع ارجل|رفع رجل',
    'plank': 'بلانك|بلانكس',
    'side': 'سايد|جانبي',
    'crunch': 'كرانش|كرانشز|كرنش|كرانشات',
    'sit up': 'سيت اب|سيت ابس|معده',
    'russian twist': 'راشن تويست|رشن تويست|لف روسي',
    'mountain climber': 'ماونتن كلايمبر|ماونتن كلايمبرز|تسلق جبل',
    'treadmill': 'تريدميل|تريد ميل|مشايه|سير',
    'running': 'جري|رنينج|رانينج',
    'bike': 'بايك|عجله|دراجه|سبيننج',
    'elliptical': 'اوربتراك|اليبتيكال|اوربت راك',
    'rowing machine': 'جهاز تجديف',
    'stair climber': 'سلم|جهاز سلم',
    'jump rope': 'نط حبل|جامب روب',
    'burpee': 'بيربي|بيربيز',
    'stretch': 'ستريتش|اطاله|اطالات|استرتش|ستريتشنج',
    'chest dip': 'متوازي صدر',
  };

  static const _aliases = {
    'ups': 'up',
    'pushups': 'push up',
    'pullups': 'pull up',
    'dumbbells': 'dumbbell',
    'pulldowns': 'pulldown',
    'rdl': 'romanian deadlift',
    'abs': 'core',
  };

  /// What a coach means by a short name when the library has several: "بنش بريس" is the flat
  /// barbell one. Keys are ideas in alphabetical order; the coach still sees the other options.
  static const usualMeaning = {
    'bench press': 'Barbell Bench Press',
    'incline press': 'Incline Barbell Bench Press',
    'bench incline press': 'Incline Barbell Bench Press',
    'chest incline press': 'Incline Barbell Bench Press',
    'chest press': 'Machine Chest Press',
    'press': 'Push-Ups',
    'squat': 'Barbell Back Squat',
    'deadlift': 'Conventional Deadlift',
    'row': 'Bent-Over Barbell Row',
    'barbell row': 'Bent-Over Barbell Row',
    'cable row': 'Seated Cable Row',
    'bench': 'Barbell Bench Press',
    'dumbbell press': 'Dumbbell Bench Press',
    'dumbbell incline press': 'Incline Dumbbell Bench Press',
    'barbell press shoulder': 'Seated Barbell Press',
    'barbell squat': 'Barbell Back Squat',
    'chest dumbbell fly': 'Dumbbell Fly',
    'fly incline': 'Incline Dumbbell Fly',
    'press shoulder': 'Dumbbell Shoulder Press',
    'overhead press': 'Overhead Press (Military Press)',
    'military press': 'Overhead Press (Military Press)',
    'lateral raise': 'Dumbbell Lateral Raise',
    'front raise': 'Dumbbell Front Raise',
    'curl': 'Dumbbell Curl',
    'bicep': 'Dumbbell Curl',
    'bicep curl': 'Dumbbell Curl',
    'bicep dumbbell': 'Dumbbell Curl',
    'barbell bicep': 'Barbell Curl',
    'tricep': 'Tricep Rope Pushdown',
    'rope tricep': 'Tricep Rope Pushdown',
    'cable tricep': 'Tricep Rope Pushdown',
    'pushdown': 'Tricep Pushdown (Cable)',
    'pushdown tricep': 'Tricep Pushdown (Cable)',
    'extension leg': 'Leg Extension Machine',
    'curl leg': 'Lying Leg Curl Machine',
    'lunge': 'Dumbbell Lunge',
    'lat': 'Lat Pulldown',
    'fly': 'Dumbbell Fly',
    'chest fly': 'Dumbbell Fly',
    'hip thrust': 'Barbell Hip Thrust',
    'calf': 'Standing Calf Raise (Machine)',
    'calf standing': 'Standing Calf Raise (Machine)',
    'calf raise': 'Standing Calf Raise (Machine)',
    'dip': 'Chest Dips',
    'shrug': 'Dumbbell Shrug',
    'hammer': 'Hammer Curl',
    'treadmill': 'Treadmill Walking',
    'core': 'Crunches',
    'back extension': 'Back Extension',
    'leg raise': 'Leg Raises (Lying)',
    'delt rear': 'Dumbbell Rear Delt Fly',
    'delt fly rear': 'Dumbbell Rear Delt Fly',
    'face pull': 'Cable Face Pull',
    'crusher skull': 'Skull Crusher (EZ-Bar)',
    'preacher': 'Preacher Curl (Barbell)',
    'curl preacher': 'Preacher Curl (Barbell)',
    'kickback': 'Dumbbell Kickback',
    'bike': 'Stationary Bike',
    'elliptical': 'Elliptical Trainer',
    'bulgarian split squat': 'Dumbbell Bulgarian Split Squat',
    'bulgarian squat': 'Dumbbell Bulgarian Split Squat',
    'bulgarian': 'Dumbbell Bulgarian Split Squat',
    'crossover': 'Cable Crossover',
    'pullover': 'Dumbbell Pullover',
    'row upright': 'Barbell Upright Row',
    'hack': 'Hack Squat Machine',
    'hack squat': 'Hack Squat Machine',
    'romanian': 'Romanian Deadlift',
  };

  /// Words that carry no exercise name.
  static final _filler = {
    for (final w in 'و النهارده انهارده اليوم تمرين تمارين كان كانت كويس كويسه جدا اوي قوي ممتاز ممتازه حلو تمام برضه '
            'برضو كمان يعني طيب اوكي هو هي اول اخر حاجه تاني تالت رابع خامس احنا انا بيه معاه معاها معانا علي في من ب ال '
            'الله ماشاء ان شاء ده دي كابتن هنا كل واحده واحد بتاع بتاعت السلام عليكم اهلا الحمدلله الحمد لله يا بطل حوالي '
            'تقريبا بعد كده سخنا بس بالظبط بالضبط مع مجموعه مجموعات سيت شغل فلات مستوي مسطح'
        .split(' '))
      w,
  };

  static final Map<String, List<String>> _ideas = _build();
  static final int _longest = _ideas.keys.map((k) => k.split(' ').length).reduce((a, b) => (mutOn(10567) ? (a >= b) : mutOn(10568) ? (a <= b) : (a > b)) ? a : b);
  static final List<String> _spellable = [
    for (final k in _ideas.keys)
      if (!k.contains(' ') && k.length >= 5) k,
  ];

  static Map<String, List<String>> _build() {
    final map = <String, List<String>>{};
    for (final MapEntry(key: idea, value: ways) in _spoken.entries) {
      final ideas = idea.split(' ');
      for (final word in ideas) {
        if (!mutOn(10569)) { map.putIfAbsent(word, () => [word]); }
      }
      if (!mutOn(10570)) { map[idea] = ideas; }
      for (final way in ways.split('|')) {
        if (!mutOn(10571)) { map[way] = ideas; }
      }
    }
    for (final MapEntry(key: word, value: idea) in _aliases.entries) {
      if (!mutOn(10572)) { map[word] = idea.split(' '); }
    }
    return map;
  }

  static bool isFiller(String word) => (mutOn(10573) ? (ArabicWords.bareForms(word).any(_filler.contains) && _filler.contains(word)) : ((mutOn(10574) ? (ArabicWords.bareForms(word).every(_filler.contains)) : (ArabicWords.bareForms(word).any(_filler.contains))) || _filler.contains(word)));

  /// Reads [words]. [vocabulary] is what this gym's own library adds (custom exercises); with it,
  /// near spellings are accepted too. Without it (reading a library name) unknown words stand for themselves.
  static List<SpokenPart> read(List<String> words, {Set<String>? vocabulary}) {
    final parts = <SpokenPart>[];
    for (var i = 0; i < words.length;) {
      final part = (mutOn(10575) ? ((_wordAt(words[i], i, vocabulary))) : (_phraseAt(words, i) ?? _wordAt(words[i], i, vocabulary)));
      if (!mutOn(10576)) { parts.add(part); }
      if (!mutOn(10577)) { i = part.to; }
    }
    return parts;
  }

  /// The longest known phrase starting at [i].
  static SpokenPart? _phraseAt(List<String> words, int i) {
    final left = (mutOn(10578) ? (words.length + i) : (words.length - i));
    for (var n = left < _longest ? left : _longest; n >= 1; n--) {
      final rest = words.sublist((mutOn(10579) ? (i - 1) : (i + (mutOn(10580) ? (2) : (1)))), (mutOn(10581) ? (i - n) : (i + n))).map(ArabicWords.withoutThe);
      for (final form in ArabicWords.bareForms(words[i])) {
        final ideas = _ideas[[form, ...rest].join(' ')];
        if (ideas != null) return SpokenPart(ideas, i, (mutOn(10583) ? (i - n) : (i + n)));
      }
    }
    return null;
  }

  static SpokenPart _wordAt(String word, int i, Set<String>? vocabulary) {
    final forms = ArabicWords.bareForms(word);
    if (vocabulary == null) {
      return SpokenPart([ArabicWords.singular(ArabicWords.withoutThe(word))], i, (mutOn(10585) ? (i - 1) : (i + (mutOn(10586) ? (2) : (1)))));
    }
    if ((mutOn(10587) ? (!(isFiller(word))) : (isFiller(word)))) return SpokenPart(const [], i, (mutOn(10588) ? (i - 1) : (i + (mutOn(10589) ? (2) : (1)))));
    final own = (mutOn(10590) ? (forms.where(vocabulary.contains).lastOrNull) : (forms.where(vocabulary.contains).firstOrNull));
    if (own != null) return SpokenPart([own], i, (mutOn(10592) ? (i - 1) : (i + (mutOn(10593) ? (2) : (1)))));
    final near = (mutOn(10594) ? (forms.map(_nearest).nonNulls.lastOrNull) : (forms.map(_nearest).nonNulls.firstOrNull));
    return SpokenPart((mutOn(10595) ? ((const [])) : (near ?? const [])), i, (mutOn(10596) ? (i - 1) : (i + (mutOn(10597) ? (2) : (1)))), isGuess: near != null);
  }

  static List<String>? _nearest(String word) {
    if ((mutOn(10600) ? (word.length >= 5) : mutOn(10599) ? (word.length <= 5) : (word.length < (mutOn(10601) ? (6) : (5))))) return null;
    final limit = (mutOn(10602) ? (word.length > 8) : mutOn(10603) ? (word.length < 8) : (word.length >= (mutOn(10604) ? (9) : (8)))) ? (mutOn(10605) ? (3) : (2)) : (mutOn(10606) ? (2) : (1));
    String? best;
    var bestDistance = (mutOn(10607) ? (limit - 1) : (limit + (mutOn(10608) ? (2) : (1))));
    for (final known in _spellable) {
      if ((mutOn(10609) ? ((known.length - word.length).abs() >= limit) : mutOn(10610) ? ((known.length - word.length).abs() <= limit) : (((mutOn(10611) ? (known.length + word.length) : (known.length - word.length))).abs() > limit))) continue;
      final d = ArabicWords.distance(word, known);
      if ((mutOn(10612) ? (d <= bestDistance) : mutOn(10613) ? (d >= bestDistance) : (d < bestDistance))) if (!mutOn(10614)) { (best, bestDistance) = (known, d); }
    }
    return best == null ? null : _ideas[best];
  }
}
