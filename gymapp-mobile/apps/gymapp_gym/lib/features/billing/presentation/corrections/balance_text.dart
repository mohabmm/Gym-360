import '../../../../core/money_text.dart';

/// Who still has money with whom: [owed] above zero is for the gym, below zero for the member.
String balanceText(double owed, {required bool isArabic}) {
  if (owed.abs() < 0.01) return isArabic ? 'الحساب خالص' : 'The account is settled';
  final money = moneyText(owed.abs(), isArabic: isArabic);
  if (owed > 0) return isArabic ? 'فاضل للجيم $money' : '$money still owed to the gym';
  return isArabic ? 'فاضل للعضو $money' : '$money still owed to the member';
}

/// What the gym gave back of its own will, beyond what was the member's.
String giftText(double gift, {required bool isArabic}) {
  final money = moneyText(gift, isArabic: isArabic);
  return isArabic ? 'الجيم اتنازل عن $money من ثمن الحصص اللي اتاخدت' : 'The gym let $money of the sessions taken go';
}
