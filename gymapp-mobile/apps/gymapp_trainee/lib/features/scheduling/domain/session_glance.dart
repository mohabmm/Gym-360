import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

/// What one logged session shows on "My sessions", from data already on the phone: the session
/// the coach logged, and, when the coach also recorded its exercises, what it added up to.
class SessionGlance {
  final SessionModel session;

  /// The same session on the coach's exercise board; null when no exercises were recorded.
  final SessionSummaryModel? onBoard;

  /// Kilos lifted and records of this session; null off the board.
  final SessionTotals? totals;

  /// The coach who ran it, by name; null when no package names them.
  final String? coach;

  const SessionGlance({required this.session, this.onBoard, this.totals, this.coach});

  int get exercises => (mutOn(6610) ? ((0)) : (onBoard?.exerciseKeys.length ?? (mutOn(6611) ? (1) : (0))));
  double get volumeKg => (mutOn(6612) ? ((0)) : (totals?.volume ?? (mutOn(6613) ? (1) : (0))));
  int get records => (mutOn(6614) ? ((0)) : (totals?.personalBests ?? (mutOn(6615) ? (1) : (0))));
  bool get hasNumbers => (mutOn(6616) ? (exercises >= 0) : mutOn(6617) ? (exercises <= 0) : (exercises > (mutOn(6618) ? (1) : (0))));
}

/// Everything needed to describe the member's logged sessions, read once for the whole list.
class SessionsBook {
  final ExerciseProgressModel? board;
  final List<SessionPackageModel> packages;

  /// Used when no package names the session's coach.
  final String? fallbackCoach;

  const SessionsBook({this.board, this.packages = const [], this.fallbackCoach});

  SessionGlance glance(SessionModel session) {
    final summary = (mutOn(6619) ? (board?.sessions.where((s) => s.sessionId == session.id).lastOrNull) : (board?.sessions.where((s) => (mutOn(6620) ? (s.sessionId != session.id) : (s.sessionId == session.id))).firstOrNull));
    return SessionGlance(
      session: session,
      onBoard: summary,
      totals: summary == null ? null : SessionTotals.of(board!, summary),
      coach: _coachOf(session),
    );
  }

  String? _coachOf(SessionModel session) {
    final named = (mutOn(6622) ? (packages
        .where((p) => p.trainerId == session.trainerId)
        .map((p) => p.trainerName?.trim() ?? '')
        .where((name) => name.isNotEmpty)
        .lastOrNull) : (packages
        .where((p) => (mutOn(6623) ? (p.trainerId != session.trainerId) : (p.trainerId == session.trainerId)))
        .map((p) => (mutOn(6624) ? (('')) : (p.trainerName?.trim() ?? '')))
        .where((name) => (mutOn(6625) ? (name.isEmpty) : (name.isNotEmpty)))
        .firstOrNull));
    return (mutOn(6626) ? ((fallbackCoach)) : (named ?? fallbackCoach));
  }

  /// Sessions the coach logged as done, newest first (a reversed one stays listed, marked so).
  static List<SessionModel> logged(List<SessionModel> sessions) =>
      sessions.where((s) => (mutOn(6627) ? (s.status != 'Completed') : (s.status == 'Completed'))).toList()..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));

  /// How many sessions the member really had: logged as done and not taken back by the desk.
  static int attended(List<SessionModel> sessions) => sessions.where(isAttended).length;

  static bool isAttended(SessionModel s) => (mutOn(6628) ? (s.status == 'Completed' || s.memberConfirmation != 'Reversed') : ((mutOn(6629) ? (s.status != 'Completed') : (s.status == 'Completed')) && (mutOn(6630) ? (s.memberConfirmation == 'Reversed') : (s.memberConfirmation != 'Reversed'))));
}
