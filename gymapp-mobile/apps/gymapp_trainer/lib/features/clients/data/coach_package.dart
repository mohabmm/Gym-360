import 'package:gymapp_core/gymapp_core.dart';

/// What a coach is running with one client right now.
class CoachPackage {
  /// The package itself, or several added up (sessions in all, used and left).
  final SessionPackageModel package;

  /// How many running packages [package] stands for.
  final int count;

  const CoachPackage(this.package, {this.count = 1});
}

/// The package [coachId] is running with a client, out of that client's [packages]: active, with
/// sessions left, and this coach's own. Another coach's package is never shown, and neither is a
/// finished one. Several running packages are added up. Null when the coach has none running.
CoachPackage? runningWithCoach(List<SessionPackageModel> packages, String? coachId) {
  final running = packages.where((p) => _isRunning(p) && _isCoachs(p, coachId)).toList();
  if (running.isEmpty) return null;
  if (running.length == 1) return CoachPackage(running.single);
  int sum(int Function(SessionPackageModel p) of) => running.fold(0, (total, p) => total + of(p));
  final all = running.first.copyWith(
    name: null,
    packageName: null,
    isTrial: running.every((p) => p.isTrial),
    totalSessions: sum((p) => p.totalSessions),
    usedSessions: sum((p) => p.usedSessions),
    remainingSessions: sum((p) => p.remainingSessions),
  );
  return CoachPackage(all, count: running.length);
}

bool _isRunning(SessionPackageModel p) => p.status.toLowerCase() == 'active' && p.remainingSessions > 0;

/// The server already narrows a coach's list to their own packages; a package that names
/// another coach is still left out (an owner who also coaches sees the whole gym's).
bool _isCoachs(SessionPackageModel p, String? coachId) => p.trainerId.isEmpty || p.trainerId == coachId;
