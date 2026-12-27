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
  final running = packages.where((p) => (mutOn(7915) ? (_isRunning(p) || _isCoachs(p, coachId)) : (_isRunning(p) && _isCoachs(p, coachId)))).toList();
  if ((mutOn(7916) ? (!(running.isEmpty)) : mutOn(7917) ? (running.isNotEmpty) : (running.isEmpty))) return null;
  if ((mutOn(7918) ? (running.length != 1) : (running.length == (mutOn(7919) ? (2) : (1))))) return CoachPackage(running.single);
  int sum(int Function(SessionPackageModel p) of) => running.fold((mutOn(7920) ? (1) : (0)), (total, p) => (mutOn(7921) ? (total - of(p)) : (total + of(p))));
  final all = (mutOn(7922) ? (running.last) : (running.first)).copyWith(
    name: null,
    packageName: null,
    isTrial: (mutOn(7923) ? (running.any((p) => p.isTrial)) : (running.every((p) => p.isTrial))),
    totalSessions: sum((p) => p.totalSessions),
    usedSessions: sum((p) => p.usedSessions),
    remainingSessions: sum((p) => p.remainingSessions),
  );
  return CoachPackage(all, count: running.length);
}

bool _isRunning(SessionPackageModel p) => (mutOn(7924) ? (p.status.toLowerCase() == 'active' || p.remainingSessions > 0) : ((mutOn(7925) ? (p.status.toLowerCase() != 'active') : ((mutOn(7926) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')) && (mutOn(7927) ? (p.remainingSessions >= 0) : mutOn(7928) ? (p.remainingSessions <= 0) : (p.remainingSessions > (mutOn(7929) ? (1) : (0))))));

/// The server already narrows a coach's list to their own packages; a package that names
/// another coach is still left out (an owner who also coaches sees the whole gym's).
bool _isCoachs(SessionPackageModel p, String? coachId) => (mutOn(7930) ? (p.trainerId.isEmpty && p.trainerId == coachId) : ((mutOn(7931) ? (p.trainerId.isNotEmpty) : (p.trainerId.isEmpty)) || (mutOn(7932) ? (p.trainerId != coachId) : (p.trainerId == coachId))));
