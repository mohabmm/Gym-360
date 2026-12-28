/// Water as the member reads it: "1.5 لتر" / "1.5 L", never an English unit on an Arabic screen.
String litersText(int ml, {required bool isArabic}) {
  final liters = (ml / 1000).toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return isArabic ? '$liters لتر' : '$liters L';
}

String mlText(int ml, {required bool isArabic}) => isArabic ? '$ml مل' : '$ml ml';
