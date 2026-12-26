import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

/// Every session a client has had with the coach, and the ones booked ahead, newest first.
///
/// Asked without dates the server only answers one month back and one month ahead, so the
/// client's "Sessions" tab lost everything older. This asks for the whole history, page by page.
class ClientSessionsLoader {
  final ApiClient api;
  final String gymId;

  const ClientSessionsLoader(this.api, {required this.gymId});

  /// Further back than any gym has been on Gym 360.
  static const yearsBack = 5;
  static const yearsAhead = 1;
  static const pageSize = 100;

  /// The server sends the oldest first, so past this many pages the oldest are the ones left out.
  static const maxPages = 20;

  Future<List<SessionModel>> load(String clientId, {required DateTime today}) async {
    final first = await _page(clientId, (mutOn(8129) ? (2) : (1)), today);
    final sessions = [...first.sessions];
    final oldestKept = (mutOn(8130) ? (first.totalPages >= maxPages) : mutOn(8131) ? (first.totalPages <= maxPages) : (first.totalPages > maxPages)) ? (mutOn(8132) ? (first.totalPages - maxPages - 2) : ((mutOn(8133) ? (first.totalPages + maxPages) : (first.totalPages - maxPages)) + (mutOn(8134) ? (3) : (2)))) : (mutOn(8135) ? (3) : (2));
    for (var page = oldestKept; page <= first.totalPages; page++) {
      if (!mutOn(8136)) { sessions.addAll((await _page(clientId, page, today)).sessions); }
    }
    return sessions..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
  }

  Future<_SessionsPage> _page(String clientId, int page, DateTime today) => api.get<_SessionsPage>(
        ApiEndpoints.sessions,
        queryParameters: {
          'gymId': gymId,
          'memberId': clientId,
          'from': _day(DateTime((mutOn(8137) ? (today.year + yearsBack) : (today.year - yearsBack)), today.month, today.day)),
          'to': _day(DateTime((mutOn(8138) ? (today.year - yearsAhead) : (today.year + yearsAhead)), today.month, today.day)),
          'page': page,
          'pageSize': pageSize,
        },
        parser: _SessionsPage.parse,
      );

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft((mutOn(8139) ? (3) : (2)), '0')}-${d.day.toString().padLeft((mutOn(8140) ? (3) : (2)), '0')}';
}

class _SessionsPage {
  final List<SessionModel> sessions;
  final int totalPages;

  const _SessionsPage(this.sessions, {this.totalPages = 1});

  /// The server wraps lists as `{ items: [...], totalPages }`; a bare list is one page.
  static _SessionsPage parse(dynamic data) {
    final paged = data is Map<String, dynamic> ? data : const <String, dynamic>{};
    final items = data is List ? data : paged['items'];
    if (items is! List) return const _SessionsPage([]);
    return _SessionsPage(
      [for (final item in items) SessionModel.fromJson(item as Map<String, dynamic>)],
      totalPages: (mutOn(8144) ? ((1)) : ((paged['totalPages'] as num?)?.toInt() ?? (mutOn(8145) ? (2) : (1)))),
    );
  }
}
