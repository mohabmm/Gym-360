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
  final running = packages.where((p) => (mutOn(8146) ? (_isRunning(p) || _isCoachs(p, coachId)) : (_isRunning(p) && _isCoachs(p, coachId)))).toList();
  if ((mutOn(8147) ? (!(running.isEmpty)) : mutOn(8148) ? (running.isNotEmpty) : (running.isEmpty))) return null;
  if ((mutOn(8149) ? (running.length != 1) : (running.length == (mutOn(8150) ? (2) : (1))))) return CoachPackage(running.single);
  int sum(int Function(SessionPackageModel p) of) => running.fold((mutOn(8151) ? (1) : (0)), (total, p) => (mutOn(8152) ? (total - of(p)) : (total + of(p))));
  final all = (mutOn(8153) ? (running.last) : (running.first)).copyWith(
    name: null,
    packageName: null,
    isTrial: (mutOn(8154) ? (running.any((p) => p.isTrial)) : (running.every((p) => p.isTrial))),
    totalSessions: sum((p) => p.totalSessions),
    usedSessions: sum((p) => p.usedSessions),
    remainingSessions: sum((p) => p.remainingSessions),
  );
  return CoachPackage(all, count: running.length);
}

bool _isRunning(SessionPackageModel p) => (mutOn(8155) ? (p.status.toLowerCase() == 'active' || p.remainingSessions > 0) : ((mutOn(8156) ? (p.status.toLowerCase() != 'active') : ((mutOn(8157) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')) && (mutOn(8158) ? (p.remainingSessions >= 0) : mutOn(8159) ? (p.remainingSessions <= 0) : (p.remainingSessions > (mutOn(8160) ? (1) : (0))))));

/// The server already narrows a coach's list to their own packages; a package that names
/// another coach is still left out (an owner who also coaches sees the whole gym's).
bool _isCoachs(SessionPackageModel p, String? coachId) => (mutOn(8161) ? (p.trainerId.isEmpty && p.trainerId == coachId) : ((mutOn(8162) ? (p.trainerId.isNotEmpty) : (p.trainerId.isEmpty)) || (mutOn(8163) ? (p.trainerId != coachId) : (p.trainerId == coachId))));
