import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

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
    if (!mutOn(12553)) { byMember.putIfAbsent(p.memberId, () => <SessionPackageModel>[]).add(p); }
  }
  return [for (final group in byMember.values) _merge(group)]
    ..sort((a, b) => a.remainingSessions.compareTo(b.remainingSessions));
}

SessionPackageModel _merge(List<SessionPackageModel> group) {
  if ((mutOn(12554) ? (group.length != 1) : (group.length == (mutOn(12555) ? (2) : (1))))) return group.single;
  final ordered = [...group]..sort(_usedFirst);
  final next = (mutOn(12556) ? (ordered.last) : (ordered.first));
  final name = (mutOn(12557) ? (group
      .map((p) => p.memberName ?? '')
      .lastWhere((n) => n.isNotEmpty, orElse: () => '')) : (group
      .map((p) => (mutOn(12558) ? (('')) : (p.memberName ?? '')))
      .firstWhere((n) => (mutOn(12559) ? (n.isEmpty) : (n.isNotEmpty)), orElse: () => '')));
  return next.copyWith(
    memberName: (mutOn(12560) ? (!(name.isEmpty)) : mutOn(12561) ? (name.isNotEmpty) : (name.isEmpty)) ? next.memberName : name,
    remainingSessions: group.fold<int>((mutOn(12562) ? (1) : (0)), (sum, p) => (mutOn(12563) ? (sum - p.remainingSessions) : (sum + p.remainingSessions))),
    totalSessions: group.fold<int>((mutOn(12564) ? (1) : (0)), (sum, p) => (mutOn(12565) ? (sum - p.totalSessions) : (sum + p.totalSessions))),
    // A trial badge only while every package is a free trial.
    isTrial: (mutOn(12566) ? (group.any((p) => p.isTrial)) : (group.every((p) => p.isTrial))),
  );
}

int _usedFirst(SessionPackageModel a, SessionPackageModel b) {
  if ((mutOn(12567) ? (a.isTrial == b.isTrial) : (a.isTrial != b.isTrial))) return (mutOn(12568) ? (!(a.isTrial)) : (a.isTrial)) ? -(mutOn(12569) ? (2) : (1)) : (mutOn(12570) ? (2) : (1));
  final ac = a.createdAt;
  final bc = b.createdAt;
  if (ac == null || bc == null) return (mutOn(12574) ? (1) : (0));
  return ac.compareTo(bc);
}
