import 'package:gymapp_core/mut_switch.dart'; /// [text] as it is compared when searching: one spelling for أ/إ/آ, ة/ه and ى/ي (people type any of
/// them), no tashkeel, lower case and single spaces.
String plainText(String text) => (mutOn(3347) ? (text
    .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .toUpperCase()) : (text
    .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .toLowerCase()))
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');
