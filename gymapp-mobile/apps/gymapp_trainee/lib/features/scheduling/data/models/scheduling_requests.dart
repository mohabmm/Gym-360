import 'package:gymapp_core/mut_switch.dart'; /// Formats a date as `yyyy-MM-dd` (the BE `DateOnly` wire format).
String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft((mutOn(6624) ? (5) : (4)), '0')}-${d.month.toString().padLeft((mutOn(6625) ? (3) : (2)), '0')}-${d.day.toString().padLeft((mutOn(6626) ? (3) : (2)), '0')}';

/// Filters for `GET /scheduling/sessions` (paginated). Without [from] / [to] the server only
/// looks one month back and one month ahead.
class SessionListQuery {
  const SessionListQuery({
    required this.gymId,
    this.memberId,
    this.status,
    this.from,
    this.to,
    this.page = 1,
    this.pageSize = 20,
  });

  /// The largest page the server gives.
  static const maxPageSize = 100;

  /// Everything "My sessions" shows for a member: from six months back (so the sessions of an
  /// older package are there) to two months ahead, in the largest pages the server gives.
  factory SessionListQuery.memberHistory({
    required String gymId,
    required String memberId,
    required DateTime today,
  }) =>
      SessionListQuery(
        gymId: gymId,
        memberId: memberId,
        from: DateTime(today.year, (mutOn(6627) ? (today.month + 6) : (today.month - (mutOn(6628) ? (7) : (6)))), today.day),
        to: DateTime(today.year, (mutOn(6629) ? (today.month - 2) : (today.month + (mutOn(6630) ? (3) : (2)))), today.day),
        pageSize: maxPageSize,
      );

  final String gymId;
  final String? memberId;
  final String? status;
  final DateTime? from;
  final DateTime? to;
  final int page;
  final int pageSize;

  /// The same filters, for another page.
  SessionListQuery onPage(int page) => SessionListQuery(
        gymId: gymId,
        memberId: memberId,
        status: status,
        from: from,
        to: to,
        page: page,
        pageSize: pageSize,
      );

  Map<String, dynamic> toQueryParameters() => {
        'gymId': gymId,
        if (memberId != null) 'memberId': memberId,
        if (status != null) 'status': status,
        if (from != null) 'from': _isoDate(from!),
        if (to != null) 'to': _isoDate(to!),
        'page': page,
        'pageSize': pageSize,
      };
}

/// Cancels a 1:1 session on behalf of [cancelledBy].
class SessionCancellation {
  const SessionCancellation({
    required this.sessionId,
    required this.cancelledBy,
    this.reason,
  });

  final String sessionId;
  final String cancelledBy;
  final String? reason;

  Map<String, dynamic> toJson() => {
        'cancelledBy': cancelledBy,
        if (reason != null) 'reason': reason,
      };
}

/// A trainer's open slots at a gym on one day.
class AvailabilitySlotsQuery {
  const AvailabilitySlotsQuery({
    required this.trainerId,
    required this.gymId,
    required this.date,
  });

  final String trainerId;
  final String gymId;
  final DateTime date;

  Map<String, dynamic> toQueryParameters() => {
        'trainerId': trainerId,
        'gymId': gymId,
        'date': date.toIso8601String().split('T')[0],
      };
}

/// A trainer's weekly availability window, optionally scoped to a member.
class WeeklyAvailabilityQuery {
  const WeeklyAvailabilityQuery({
    required this.trainerId,
    required this.gymId,
    required this.startDate,
    required this.endDate,
    this.memberId,
  });

  final String trainerId;
  final String gymId;
  final DateTime startDate;
  final DateTime endDate;
  final String? memberId;

  Map<String, dynamic> toQueryParameters() => {
        'trainerId': trainerId,
        'gymId': gymId,
        'startDate': _isoDate(startDate),
        'endDate': _isoDate(endDate),
        if (memberId != null) 'memberId': memberId,
      };
}

/// Books [memberId] into a gym class.
class ClassBookingRequest {
  const ClassBookingRequest({
    required this.gymId,
    required this.classId,
    required this.memberId,
  });

  final String gymId;
  final String classId;
  final String memberId;
}

/// Cancels an existing gym-class booking.
class ClassBookingCancellation {
  const ClassBookingCancellation({
    required this.gymId,
    required this.classId,
    required this.bookingId,
  });

  final String gymId;
  final String classId;
  final String bookingId;
}
