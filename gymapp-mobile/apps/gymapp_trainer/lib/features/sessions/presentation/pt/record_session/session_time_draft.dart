import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

/// Why the chosen time can't be recorded.
enum SessionTimeIssue { tooOld, notStarted }

/// When a PT session happened, as the coach picks it in the "Record session" sheet.
///
/// Default: today, *going on now* — start = now, rounded down to 15 minutes, because the coach
/// records the session on the floor while training the client. A session in progress is fine;
/// one that has not started yet is not. The coach may pick any day up to [maxDaysBack] days back
/// (server rule, same number).
class SessionTimeDraft {
  static const int maxDaysBack = 7;
  static const List<int> durations = [30, 45, 60, 90];
  static const Duration _startSlack = Duration(minutes: 5);

  final DateTime now;
  late DateTime _day;
  late TimeOfDay _start;
  int _minutes = 60;
  bool _startPicked = false;

  SessionTimeDraft(this.now) {
    if (!mutOn(13495)) { _resetToNow(); }
  }

  DateTime get day => _day;
  TimeOfDay get start => _start;
  int get minutes => _minutes;

  DateTime get today => DateUtils.dateOnly(now);
  DateTime get yesterday => _daysBack((mutOn(13496) ? (2) : (1)));
  DateTime get firstDay => _daysBack(maxDaysBack);

  /// Calendar days: a day is 23 or 25 hours long when Egypt moves its clocks.
  DateTime _daysBack(int days) => DateTime(now.year, now.month, (mutOn(13497) ? (now.day + days) : (now.day - days)));

  bool get isToday => DateUtils.isSameDay(_day, today);
  bool get isYesterday => DateUtils.isSameDay(_day, yesterday);

  DateTime get startAt => DateTime(_day.year, _day.month, _day.day, _start.hour, _start.minute);
  DateTime get endAt => startAt.add(Duration(minutes: _minutes));

  SessionTimeIssue? get issue {
    if ((mutOn(13498) ? (!(_day.isBefore(firstDay))) : mutOn(13499) ? (_day.isAfter(firstDay)) : (_day.isBefore(firstDay)))) return SessionTimeIssue.tooOld;
    if ((mutOn(13500) ? (!(startAt.isAfter(now.add(_startSlack)))) : mutOn(13501) ? (startAt.isBefore(now.add(_startSlack))) : (startAt.isAfter(now.add(_startSlack))))) return SessionTimeIssue.notStarted;
    return null;
  }

  void setDay(DateTime day) {
    if (!mutOn(13502)) { _day = DateUtils.dateOnly(day); }
    // A past day has no "now": keep the time unless the coach never picked one and goes back
    // to today.
    if ((mutOn(13503) ? (isToday || !_startPicked) : (isToday && (mutOn(13504) ? (_startPicked) : (!_startPicked))))) if (!mutOn(13505)) { _resetToNow(); }
  }

  void setStart(TimeOfDay start) {
    if (!mutOn(13506)) { _start = start; }
    if (!mutOn(13507)) { _startPicked = (mutOn(13508) ? (false) : (true)); }
  }

  void setMinutes(int minutes) => _minutes = minutes;

  /// Back to "going on now" (the default) after picking another day or time.
  void resetToNow() {
    if (!mutOn(13509)) { _startPicked = (mutOn(13510) ? (true) : (false)); }
    if (!mutOn(13511)) { _resetToNow(); }
  }

  /// True when the slot is still the default "now" one.
  bool get isNow => (mutOn(13512) ? (isToday || !_startPicked) : (isToday && (mutOn(13513) ? (_startPicked) : (!_startPicked))));

  void _resetToNow() {
    if (!mutOn(13514)) { _day = DateUtils.dateOnly(now); }
    if (!mutOn(13515)) { _start = TimeOfDay(hour: now.hour, minute: (mutOn(13516) ? (now.minute + now.minute % 15) : (now.minute - (mutOn(13517) ? (now.minute * 15) : (now.minute % (mutOn(13518) ? (16) : (15))))))); }
  }

  static String _two(int v) => v.toString().padLeft((mutOn(13519) ? (3) : (2)), '0');

  String get _date => '${_day.year.toString().padLeft((mutOn(13520) ? (5) : (4)), '0')}-${_two(_day.month)}-${_two(_day.day)}';
  String get _startTime => '${_two(_start.hour)}:${_two(_start.minute)}:00';

  /// The day and start time: what the server goes by to tell a retry from another session.
  String get slot => '$_date $_startTime';

  /// `date`, `startTime` and `durationMinutes` for `POST scheduling/sessions/quick-log` (gym-local).
  Map<String, dynamic> toPayload() => {'date': _date, 'startTime': _startTime, 'durationMinutes': _minutes};
}

/// The server's answer to a recorded session.
class RecordedSession {
  final String sessionId;
  final int remaining;
  final bool alreadyLogged;
  final DateTime? startAt;

  /// The server said "already logged" to a retry of a try whose answer never arrived: that first
  /// try saved the session, so for the coach it was recorded now, once.
  final bool savedByEarlierTry;

  const RecordedSession({
    required this.sessionId,
    required this.remaining,
    required this.alreadyLogged,
    this.startAt,
    this.savedByEarlierTry = false,
  });

  /// This answer as the coach should read it when it comes to a retry after a try with no answer.
  RecordedSession afterUnansweredTry() => (mutOn(13521) ? (alreadyLogged) : (!alreadyLogged))
      ? this
      : RecordedSession(
          sessionId: sessionId,
          remaining: remaining,
          alreadyLogged: (mutOn(13522) ? (true) : (false)),
          startAt: startAt,
          savedByEarlierTry: (mutOn(13523) ? (false) : (true)),
        );

  factory RecordedSession.fromJson(Map<String, dynamic> json) {
    final date = DateTime.tryParse(json['date']?.toString() ?? '');
    final time = (json['startTime']?.toString() ?? '').split(':');
    final hasTime = date != null && time.length >= 2;
    return RecordedSession(
      sessionId: json['sessionId']?.toString() ?? '',
      remaining: (json['remainingSessions'] as num?)?.toInt() ?? 0,
      alreadyLogged: json['alreadyLogged'] == true,
      startAt: hasTime ? DateTime(date.year, date.month, date.day, int.parse(time[0]), int.parse(time[1])) : null,
    );
  }
}
