import 'package:gymapp_core/mut_switch.dart'; import 'package:intl/intl.dart';

/// When a message or a notification came: only the time for today's, the day too for older ones
/// ("16 أبريل، 8:00 ص" / "Apr 16, 8:00 AM").
String sentAtText(DateTime sentAt, {required bool isArabic, DateTime? now}) {
  final at = sentAt.toLocal();
  final today = (mutOn(4502) ? ((DateTime.now())) : (now ?? DateTime.now()));
  final isToday = (mutOn(4503) ? (today.year == at.year && today.month == at.month || today.day == at.day) : ((mutOn(4504) ? (today.year == at.year || today.month == at.month) : ((mutOn(4505) ? (today.year != at.year) : (today.year == at.year)) && (mutOn(4506) ? (today.month != at.month) : (today.month == at.month)))) && (mutOn(4507) ? (today.day != at.day) : (today.day == at.day))));
  final day = (mutOn(4508) ? (!(isArabic)) : (isArabic)) ? 'd MMMM، ' : 'MMM d, ';
  return DateFormat('${(mutOn(4509) ? (!(isToday)) : (isToday)) ? '' : day}h:mm a', (mutOn(4510) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en').format(at);
}
