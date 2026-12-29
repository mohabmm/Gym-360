import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../../core/providers.dart';

/// The sessions the server said a client has left, right after the coach recorded a session.
class RecordedBalance {
  final int remaining;
  final DateTime at;

  /// A session was undone, so a list that has not caught up shows too few and not too many.
  final bool givenBack;
  const RecordedBalance({required this.remaining, required this.at, this.givenBack = false});

  bool _isBehind(SessionPackageModel package) =>
      givenBack ? package.remainingSessions < remaining : package.remainingSessions > remaining;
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
    state = {...state, memberId: RecordedBalance(remaining: remaining, at: ref.read(clockProvider)())};
  }

  /// A session was undone: [packages], as they are on screen now, have one more. With no package or
  /// two to train on there is no telling which: then the count of before only stops standing in.
  void giveBack(String memberId, List<SessionPackageModel> packages) {
    final running = _trainable(packages, memberId);
    state = {
      for (final other in state.entries) if (other.key != memberId) other.key: other.value,
      if (running.length == 1)
        memberId: RecordedBalance(
            remaining: running.single.remainingSessions + 1, at: ref.read(clockProvider)(), givenBack: true),
    };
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
/// recorded count (or is past it, after another session) is left as the server sent it.
List<SessionPackageModel> withRecordedSessions(
  List<SessionPackageModel> packages,
  Map<String, RecordedBalance> recorded,
  DateTime now,
) {
  if (recorded.isEmpty) return packages;
  return [for (final p in packages) _counted(p, packages, recorded[p.memberId], now)];
}

SessionPackageModel _counted(
  SessionPackageModel package,
  List<SessionPackageModel> all,
  RecordedBalance? recorded,
  DateTime now,
) {
  if (recorded == null || now.difference(recorded.at) > recordedBalanceHolds) return package;
  if (!_canTrainOn(package) || !recorded._isBehind(package)) return package;
  if (_trainable(all, package.memberId).length != 1) return package;
  return package.copyWith(
    remainingSessions: recorded.remaining,
    usedSessions: package.totalSessions - recorded.remaining,
  );
}

List<SessionPackageModel> _trainable(List<SessionPackageModel> all, String memberId) =>
    [for (final p in all) if (p.memberId == memberId && _canTrainOn(p)) p];

bool _canTrainOn(SessionPackageModel p) => p.status.toLowerCase() == 'active' && p.remainingSessions > 0;
