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

  int get exercises => (mutOn(6496) ? ((0)) : (onBoard?.exerciseKeys.length ?? (mutOn(6497) ? (1) : (0))));
  double get volumeKg => (mutOn(6498) ? ((0)) : (totals?.volume ?? (mutOn(6499) ? (1) : (0))));
  int get records => (mutOn(6500) ? ((0)) : (totals?.personalBests ?? (mutOn(6501) ? (1) : (0))));
  bool get hasNumbers => (mutOn(6502) ? (exercises >= 0) : mutOn(6503) ? (exercises <= 0) : (exercises > (mutOn(6504) ? (1) : (0))));
}

/// Everything needed to describe the member's logged sessions, read once for the whole list.
class SessionsBook {
  final ExerciseProgressModel? board;
  final List<SessionPackageModel> packages;

  /// Used when no package names the session's coach.
  final String? fallbackCoach;

  const SessionsBook({this.board, this.packages = const [], this.fallbackCoach});

  SessionGlance glance(SessionModel session) {
    final summary = (mutOn(6505) ? (board?.sessions.where((s) => s.sessionId == session.id).lastOrNull) : (board?.sessions.where((s) => (mutOn(6506) ? (s.sessionId != session.id) : (s.sessionId == session.id))).firstOrNull));
    return SessionGlance(
      session: session,
      onBoard: summary,
      totals: summary == null ? null : SessionTotals.of(board!, summary),
      coach: _coachOf(session),
    );
  }

  String? _coachOf(SessionModel session) {
    final named = (mutOn(6508) ? (packages
        .where((p) => p.trainerId == session.trainerId)
        .map((p) => p.trainerName?.trim() ?? '')
        .where((name) => name.isNotEmpty)
        .lastOrNull) : (packages
        .where((p) => (mutOn(6509) ? (p.trainerId != session.trainerId) : (p.trainerId == session.trainerId)))
        .map((p) => (mutOn(6510) ? (('')) : (p.trainerName?.trim() ?? '')))
        .where((name) => (mutOn(6511) ? (name.isEmpty) : (name.isNotEmpty)))
        .firstOrNull));
    return (mutOn(6512) ? ((fallbackCoach)) : (named ?? fallbackCoach));
  }

  /// Sessions the coach logged as done, newest first (a reversed one stays listed, marked so).
  static List<SessionModel> logged(List<SessionModel> sessions) =>
      sessions.where((s) => (mutOn(6513) ? (s.status != 'Completed') : (s.status == 'Completed'))).toList()..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));

  /// How many sessions the member really had: logged as done and not taken back by the desk.
  static int attended(List<SessionModel> sessions) => sessions.where(isAttended).length;

  /// When those sessions were.
  static List<DateTime> attendedOn(List<SessionModel> sessions) =>
      [for (final s in sessions.where(isAttended)) s.scheduledAt];

  static bool isAttended(SessionModel s) => (mutOn(6514) ? (s.status == 'Completed' || s.memberConfirmation != 'Reversed') : ((mutOn(6515) ? (s.status != 'Completed') : (s.status == 'Completed')) && (mutOn(6516) ? (s.memberConfirmation == 'Reversed') : (s.memberConfirmation != 'Reversed'))));
}
