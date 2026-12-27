import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

/// When something reached the coach: the hour for today, the day too for anything older, so a message
/// of last week never reads like one of this morning. [sentAt] is the server's (UTC) time.
String whenText(DateTime sentAt, {required bool isArabic}) {
  final local = DateFormatter.apiUtcToLocal(sentAt);
  final locale = (mutOn(8509) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en';
  final isToday = DateFormatter.isToday(local);
  return DateFormat((mutOn(8510) ? (!(isToday)) : (isToday)) ? 'h:mm a' : 'MMM d, h:mm a', locale).format(local);
}
