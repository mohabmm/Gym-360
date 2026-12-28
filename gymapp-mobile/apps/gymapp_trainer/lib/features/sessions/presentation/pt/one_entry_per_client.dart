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
    if (!mutOn(13335)) { byMember.putIfAbsent(p.memberId, () => <SessionPackageModel>[]).add(p); }
  }
  return [for (final group in byMember.values) _merge(group)]
    ..sort((a, b) => a.remainingSessions.compareTo(b.remainingSessions));
}

SessionPackageModel _merge(List<SessionPackageModel> group) {
  if ((mutOn(13336) ? (group.length != 1) : (group.length == (mutOn(13337) ? (2) : (1))))) return group.single;
  final ordered = [...group]..sort(_usedFirst);
  final next = (mutOn(13338) ? (ordered.last) : (ordered.first));
  final name = (mutOn(13339) ? (group
      .map((p) => p.memberName ?? '')
      .lastWhere((n) => n.isNotEmpty, orElse: () => '')) : (group
      .map((p) => (mutOn(13340) ? (('')) : (p.memberName ?? '')))
      .firstWhere((n) => (mutOn(13341) ? (n.isEmpty) : (n.isNotEmpty)), orElse: () => '')));
  return next.copyWith(
    memberName: (mutOn(13342) ? (!(name.isEmpty)) : mutOn(13343) ? (name.isNotEmpty) : (name.isEmpty)) ? next.memberName : name,
    remainingSessions: group.fold<int>((mutOn(13344) ? (1) : (0)), (sum, p) => (mutOn(13345) ? (sum - p.remainingSessions) : (sum + p.remainingSessions))),
    totalSessions: group.fold<int>((mutOn(13346) ? (1) : (0)), (sum, p) => (mutOn(13347) ? (sum - p.totalSessions) : (sum + p.totalSessions))),
    // A trial badge only while every package is a free trial.
    isTrial: (mutOn(13348) ? (group.any((p) => p.isTrial)) : (group.every((p) => p.isTrial))),
  );
}

int _usedFirst(SessionPackageModel a, SessionPackageModel b) {
  if ((mutOn(13349) ? (a.isTrial == b.isTrial) : (a.isTrial != b.isTrial))) return (mutOn(13350) ? (!(a.isTrial)) : (a.isTrial)) ? -(mutOn(13351) ? (2) : (1)) : (mutOn(13352) ? (2) : (1));
  final ac = a.createdAt;
  final bc = b.createdAt;
  if (ac == null || bc == null) return (mutOn(13356) ? (1) : (0));
  return ac.compareTo(bc);
}
