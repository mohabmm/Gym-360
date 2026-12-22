/// Arabic wording for a number of sessions, following the Arabic plural rules:
/// one «حصة واحدة», two «حصتين», 3–10 «حصص», 11 and up «حصة».
String sessionsAr(int n) {
  if (n == 1) return 'حصة واحدة';
  if (n == 2) return 'حصتين';
  return n >= 3 && n <= 10 ? '$n حصص' : '$n حصة';
}
