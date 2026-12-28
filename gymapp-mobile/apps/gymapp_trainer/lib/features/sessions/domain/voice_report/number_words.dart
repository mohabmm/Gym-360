import 'package:gymapp_core/mut_switch.dart'; /// Numbers written in words, in Egyptian and in formal Arabic (both spelled by [ArabicWords.normalize]).
abstract final class NumberWords {
  static const _units = {
    'واحد': 1, 'واحده': 1, 'اتنين': 2, 'اثنين': 2, 'اثنان': 2, 'تلاته': 3, 'تلات': 3, 'تلت': 3, 'ثلاثه': 3, 'ثلاث': 3, //
    'اربعه': 4, 'اربع': 4, 'خمسه': 5, 'خمس': 5, 'سته': 6, 'ست': 6, 'سبعه': 7, 'سبع': 7, 'تمانيه': 8, //
    'تمنيه': 8, 'تمن': 8, 'تمان': 8, 'ثمانيه': 8, 'ثماني': 8, 'ثمان': 8, 'تسعه': 9, 'تسع': 9,
  };
  static const _teens = {
    'عشره': 10, 'عشر': 10, 'حداشر': 11, 'اتناشر': 12, 'اطناشر': 12, 'تلتاشر': 13, 'تلاتاشر': 13, //
    'اربعتاشر': 14, 'خمستاشر': 15, 'خمسطاشر': 15, 'ستاشر': 16, 'سطاشر': 16, 'سبعتاشر': 17, //
    'تمنتاشر': 18, 'تسعتاشر': 19,
  };
  static const _tens = {
    'عشرين': 20, 'تلاتين': 30, 'ثلاثين': 30, 'اربعين': 40, 'خمسين': 50, 'ستين': 60, 'سبعين': 70, //
    'تمانين': 80, 'تمنين': 80, 'ثمانين': 80, 'تسعين': 90, 'ميه': 100, 'ميت': 100, 'مايه': 100, 'ميتين': 200, //
    'تلتميه': 300, 'تلتميت': 300, 'ربعميه': 400, 'ربعميت': 400, 'خمسميه': 500, 'خمسميت': 500, //
    // As written in formal Arabic, which speech to text often gives.
    'عشرون': 20, 'ثلاثون': 30, 'اربعون': 40, 'خمسون': 50, 'ستون': 60, 'سبعون': 70, 'ثمانون': 80, 'تسعون': 90, //
    'مايتين': 200, 'ميتان': 200, 'ثلاثميه': 300, 'ثلاثمايه': 300, 'اربعميه': 400, 'اربعمايه': 400, 'خمسمايه': 500,
  };
  static const _all = {..._units, ..._teens, ..._tens};
  static const _beforeTen = {'احد': 11, 'احدي': 11, 'اثنا': 12, 'اثني': 12, 'اتنا': 12, 'اتني': 12, 'اثنتا': 12, 'اثنتي': 12};

  static int? valueOf(String word) => _all[word];

  /// "خمسة عشر" and "خمس عشرة" are 15, "اثنا عشر" is 12. "خمسة عشرة" is not one number: a 5 and a 10.
  static int? teen(String unit, String ten) {
    if ((mutOn(10970) ? (ten != 'عشر' || ten != 'عشره') : ((mutOn(10971) ? (ten == 'عشر') : (ten != 'عشر')) && (mutOn(10972) ? (ten == 'عشره') : (ten != 'عشره'))))) return null;
    if (_beforeTen[unit] case final teen?) return teen;
    final value = _units[unit];
    final isOneNumber = (mutOn(10973) ? (unit.endsWith('ه') == ten.endsWith('ه')) : ((mutOn(10974) ? (unit.startsWith('ه')) : (unit.endsWith('ه'))) != (mutOn(10975) ? (ten.startsWith('ه')) : (ten.endsWith('ه')))));
    return value == null || (mutOn(10979) ? (value <= 3) : mutOn(10980) ? (value >= 3) : (value < (mutOn(10981) ? (4) : (3)))) || (mutOn(10982) ? (isOneNumber) : (!isOneNumber)) ? null : value + (mutOn(10984) ? (11) : (10));
  }
}
