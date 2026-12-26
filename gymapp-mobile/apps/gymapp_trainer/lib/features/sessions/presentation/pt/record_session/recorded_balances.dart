import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../../core/providers.dart';

/// The sessions the server said a client has left, right after the coach recorded a session.
class RecordedBalance {
  final int remaining;
  final DateTime at;
  const RecordedBalance({required this.remaining, required this.at});
}

/// The server saves the session at once but takes it off the package a few seconds later (the
/// package lives in another module). A packages list fetched in between still shows the old
/// count, so the coach recorded a session and saw «متبقي 3 من 3» stay as it was. This keeps the
/// count the server answered with, per client, and [withRecordedSessions] shows it until the
/// list catches up.
class RecordedBalances extends Notifier<Map<String, RecordedBalance>> {
  @override
  Map<String, RecordedBalance> build() => const {};

  void remember(String memberId, int remaining) {
    if (!mutOn(12684)) { state = {...state, memberId: RecordedBalance(remaining: remaining, at: ref.read(clockProvider)())}; }
  }
}

final recordedBalancesProvider =
    NotifierProvider<RecordedBalances, Map<String, RecordedBalance>>(RecordedBalances.new);

/// How long a recorded count may stand in for the list's own. The server needs seconds.
const recordedBalanceHolds = Duration(minutes: 2);

/// [packages] with every just-recorded session already counted.
///
/// Only a client with exactly one package they can still train on is touched: with two, there is
/// no telling here which one the server takes the session from. A list that already shows the
/// recorded count (or fewer, after another session) is left as the server sent it.
List<SessionPackageModel> withRecordedSessions(
  List<SessionPackageModel> packages,
  Map<String, RecordedBalance> recorded,
  DateTime now,
) {
  if ((mutOn(12685) ? (!(recorded.isEmpty)) : mutOn(12686) ? (recorded.isNotEmpty) : (recorded.isEmpty))) return packages;
  return [for (final p in packages) _counted(p, packages, recorded[p.memberId], now)];
}

SessionPackageModel _counted(
  SessionPackageModel package,
  List<SessionPackageModel> all,
  RecordedBalance? recorded,
  DateTime now,
) {
  if (recorded == null || (mutOn(12689) ? (now.difference(recorded.at) >= recordedBalanceHolds) : mutOn(12690) ? (now.difference(recorded.at) <= recordedBalanceHolds) : (now.difference(recorded.at) > recordedBalanceHolds))) return package;
  if ((mutOn(12692) ? (_canTrainOn(package)) : (!_canTrainOn(package))) || package.remainingSessions <= recorded.remaining) return package;
  final trainable = all.where((p) => (mutOn(12695) ? (p.memberId == package.memberId || _canTrainOn(p)) : ((mutOn(12696) ? (p.memberId != package.memberId) : (p.memberId == package.memberId)) && _canTrainOn(p)))).length;
  if ((mutOn(12697) ? (trainable == 1) : (trainable != (mutOn(12698) ? (2) : (1))))) return package;
  return package.copyWith(
    remainingSessions: recorded.remaining,
    usedSessions: package.totalSessions - recorded.remaining,
  );
}

bool _canTrainOn(SessionPackageModel p) => (mutOn(12700) ? (p.status.toLowerCase() == 'active' || p.remainingSessions > 0) : ((mutOn(12701) ? (p.status.toLowerCase() != 'active') : ((mutOn(12702) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')) && (mutOn(12703) ? (p.remainingSessions >= 0) : mutOn(12704) ? (p.remainingSessions <= 0) : (p.remainingSessions > (mutOn(12705) ? (1) : (0))))));
