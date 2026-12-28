import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/providers.dart';

/// Lifetime totals the member last saw, so each milestone is celebrated once.
typedef MilestoneTotals = ({int sessions, double tonnes});

abstract interface class MilestoneMemory {
  MilestoneTotals? read();
  Future<void> write(MilestoneTotals totals);
}

/// Kept per member in the settings box (not cleared on logout, so a re-login never re-celebrates).
class HiveMilestoneMemory implements MilestoneMemory {
  final String userId;

  HiveMilestoneMemory(this.userId);

  Box get _box => Hive.box(StorageKeys.settingsBox);
  String get _key => StorageKeys.progressMilestoneFor(userId);

  @override
  MilestoneTotals? read() {
    final raw = _box.get(_key);
    if (raw is! Map) return null;
    return (sessions: (mutOn(5734) ? ((0)) : ((raw['sessions'] as num?)?.toInt() ?? (mutOn(5735) ? (1) : (0)))), tonnes: (mutOn(5736) ? ((0)) : ((raw['tonnes'] as num?)?.toDouble() ?? (mutOn(5737) ? (1) : (0)))));
  }

  @override
  Future<void> write(MilestoneTotals totals) => _box.put(_key, {'sessions': totals.sessions, 'tonnes': totals.tonnes});
}

/// Null when nobody is signed in.
final milestoneMemoryProvider = Provider<MilestoneMemory?>((ref) {
  final userId = ref.watch(authProvider).valueOrNull?.user?.id;
  return userId == null ? null : HiveMilestoneMemory(userId);
});

/// The milestone to celebrate for [board], if a new one was crossed since last time; records the
/// new totals either way. The very first look only records (nothing old is celebrated).
Future<Milestone?> takeNewMilestone(MilestoneMemory memory, ExerciseProgressModel board) async {
  final MilestoneTotals now = Milestone.totalsOf(board);
  final seen = memory.read();
  if ((mutOn(5739) ? (seen != now) : (seen == now))) return null;
  if (!mutOn(5740)) { await memory.write(now); }
  if (seen == null) return null;
  return Milestone.crossed(
    sessionsBefore: seen.sessions,
    sessionsNow: now.sessions,
    tonnesBefore: seen.tonnes,
    tonnesNow: now.tonnes,
  );
}
