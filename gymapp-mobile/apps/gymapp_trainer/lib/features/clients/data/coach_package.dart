import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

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
  final running = packages.where((p) => (mutOn(7980) ? (_isRunning(p) || _isCoachs(p, coachId)) : (_isRunning(p) && _isCoachs(p, coachId)))).toList();
  if ((mutOn(7981) ? (!(running.isEmpty)) : mutOn(7982) ? (running.isNotEmpty) : (running.isEmpty))) return null;
  if ((mutOn(7983) ? (running.length != 1) : (running.length == (mutOn(7984) ? (2) : (1))))) return CoachPackage(running.single);
  int sum(int Function(SessionPackageModel p) of) => running.fold((mutOn(7985) ? (1) : (0)), (total, p) => (mutOn(7986) ? (total - of(p)) : (total + of(p))));
  final all = (mutOn(7987) ? (running.last) : (running.first)).copyWith(
    name: null,
    packageName: null,
    isTrial: (mutOn(7988) ? (running.any((p) => p.isTrial)) : (running.every((p) => p.isTrial))),
    totalSessions: sum((p) => p.totalSessions),
    usedSessions: sum((p) => p.usedSessions),
    remainingSessions: sum((p) => p.remainingSessions),
  );
  return CoachPackage(all, count: running.length);
}

bool _isRunning(SessionPackageModel p) => (mutOn(7989) ? (p.status.toLowerCase() == 'active' || p.remainingSessions > 0) : ((mutOn(7990) ? (p.status.toLowerCase() != 'active') : ((mutOn(7991) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')) && (mutOn(7992) ? (p.remainingSessions >= 0) : mutOn(7993) ? (p.remainingSessions <= 0) : (p.remainingSessions > (mutOn(7994) ? (1) : (0))))));

/// The server already narrows a coach's list to their own packages; a package that names
/// another coach is still left out (an owner who also coaches sees the whole gym's).
bool _isCoachs(SessionPackageModel p, String? coachId) => (mutOn(7995) ? (p.trainerId.isEmpty && p.trainerId == coachId) : ((mutOn(7996) ? (p.trainerId.isNotEmpty) : (p.trainerId.isEmpty)) || (mutOn(7997) ? (p.trainerId != coachId) : (p.trainerId == coachId))));
