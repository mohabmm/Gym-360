import 'package:gymapp_core/gymapp_core.dart';

/// The coach's clients, one entry each, built from their active packages.
///
/// A client can hold more than one active package (say a free package from the desk and a
/// paid one). The coach's lists show clients, not packages, so such a client appears once:
/// the sessions of all their packages are added up, and the entry is based on the package
/// the server uses next (a free trial first, then the oldest), as the server does when a
/// session is recorded. Fewest sessions left first.
List<SessionPackageModel> oneEntryPerClient(List<SessionPackageModel> packages) {
  final byMember = <String, List<SessionPackageModel>>{};
  for (final p in packages) {
    byMember.putIfAbsent(p.memberId, () => <SessionPackageModel>[]).add(p);
  }
  return [for (final group in byMember.values) _merge(group)]
    ..sort((a, b) => a.remainingSessions.compareTo(b.remainingSessions));
}

SessionPackageModel _merge(List<SessionPackageModel> group) {
  if (group.length == 1) return group.single;
  final ordered = [...group]..sort(_usedFirst);
  final next = ordered.first;
  final name = group
      .map((p) => p.memberName ?? '')
      .firstWhere((n) => n.isNotEmpty, orElse: () => '');
  return next.copyWith(
    memberName: name.isEmpty ? next.memberName : name,
    remainingSessions: group.fold<int>(0, (sum, p) => sum + p.remainingSessions),
    totalSessions: group.fold<int>(0, (sum, p) => sum + p.totalSessions),
    // A trial badge only while every package is a free trial.
    isTrial: group.every((p) => p.isTrial),
  );
}

int _usedFirst(SessionPackageModel a, SessionPackageModel b) {
  if (a.isTrial != b.isTrial) return a.isTrial ? -1 : 1;
  final ac = a.createdAt;
  final bc = b.createdAt;
  if (ac == null || bc == null) return 0;
  return ac.compareTo(bc);
}
