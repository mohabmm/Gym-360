/// «كابتن كريم» / "Coach Karim", also when the desk typed the title into the name.
String coachTitle(String name, {required bool isArabic}) {
  final bare = name.trim().replaceFirst(RegExp(r'^(ال)?كابتن\s+|^(captain|coach)\s+', caseSensitive: false), '');
  return isArabic ? 'كابتن $bare' : 'Coach $bare';
}
