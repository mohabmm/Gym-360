import 'package:intl/intl.dart';

/// When a message or a notification came: only the time for today's, the day too for older ones
/// ("16 أبريل، 8:00 ص" / "Apr 16, 8:00 AM").
String sentAtText(DateTime sentAt, {required bool isArabic, DateTime? now}) {
  final at = sentAt.toLocal();
  final today = now ?? DateTime.now();
  final isToday = today.year == at.year && today.month == at.month && today.day == at.day;
  final day = isArabic ? 'd MMMM، ' : 'MMM d, ';
  return DateFormat('${isToday ? '' : day}h:mm a', isArabic ? 'ar' : 'en').format(at);
}
