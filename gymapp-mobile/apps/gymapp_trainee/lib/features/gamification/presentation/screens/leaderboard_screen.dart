import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../providers/gamification_providers.dart';

class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(4688) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final leaderboardAsync = ref.watch(leaderboardProvider);
    final selectedType = ref.watch(selectedLeaderboardTypeProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4689) ? (!(isArabic)) : (isArabic)) ? 'المتصدرون' : 'Leaderboard'),
      ),
      body: TabletBody(child: Column(
        children: [
          // Type selector
          Padding(
            padding: const EdgeInsets.all(16),
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(
                    value: 'attendance',
                    label: Text((mutOn(4690) ? (!(isArabic)) : (isArabic)) ? 'الحضور' : 'Attendance')),
                ButtonSegment(
                    value: 'weightloss',
                    label: Text((mutOn(4691) ? (!(isArabic)) : (isArabic)) ? 'فقدان الوزن' : 'Weight Loss')),
                ButtonSegment(
                    value: 'consistency',
                    label: Text((mutOn(4692) ? (!(isArabic)) : (isArabic)) ? 'الالتزام' : 'Consistency')),
              ],
              selected: {selectedType},
              onSelectionChanged: (sel) {
                if (!mutOn(4693)) { ref.read(selectedLeaderboardTypeProvider.notifier).state =
                    (mutOn(4694) ? (sel.last) : (sel.first)); }
              },
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(leaderboardProvider),
              child: leaderboardAsync.when(
                data: (board) {
                  if ((mutOn(4695) ? (!(board.entries.isEmpty)) : mutOn(4696) ? (board.entries.isNotEmpty) : (board.entries.isEmpty))) {
                    return EmptyState(
                      icon: Icons.leaderboard_outlined,
                      title: (mutOn(4697) ? (!(isArabic)) : (isArabic))
                          ? 'لا توجد بيانات بعد'
                          : 'No data yet',
                    );
                  }
                  return Column(
                    children: [
                      // My position
                      if (board.myPosition != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 4),
                          child: AppCard(
                            child: ListTile(
                              leading: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primary,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(
                                    '#${board.myPosition!.position}',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                              title: Text(
                                (mutOn(4699) ? (!(isArabic)) : (isArabic))
                                    ? 'مركزي الحالي'
                                    : 'My Current Rank',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              trailing: Text(
                                '${board.myPosition!.score.toStringAsFixed(0)} ${(mutOn(4700) ? (!(isArabic)) : (isArabic)) ? 'نقطة' : 'pts'}',
                                style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),

                      // List
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: board.entries.length,
                          itemBuilder: (context, index) {
                            final entry = board.entries[index];
                            return _LeaderboardEntryTile(
                              entry: entry,
                              isArabic: isArabic,
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => AppErrorWidget(
                  message: e.toString(),
                  onRetry: () => ref.invalidate(leaderboardProvider),
                ),
              ),
            ),
          ),
        ],
      )),
    );
  }
}

class _LeaderboardEntryTile extends StatelessWidget {
  final LeaderboardEntryModel entry;
  final bool isArabic;

  const _LeaderboardEntryTile(
      {required this.entry, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    Color? rankColor;
    IconData? rankIcon;
    if ((mutOn(4701) ? (entry.position != 1) : (entry.position == 1))) {
      if (!mutOn(4702)) { rankColor = Colors.amber; }
      if (!mutOn(4703)) { rankIcon = Icons.emoji_events; }
    } else if ((mutOn(4704) ? (entry.position != 2) : (entry.position == 2))) {
      if (!mutOn(4705)) { rankColor = Colors.grey[400]; }
      if (!mutOn(4706)) { rankIcon = Icons.emoji_events; }
    } else if ((mutOn(4707) ? (entry.position != 3) : (entry.position == 3))) {
      if (!mutOn(4708)) { rankColor = Colors.brown[400]; }
      if (!mutOn(4709)) { rankIcon = Icons.emoji_events; }
    }

    return ListTile(
      leading: rankIcon != null
          ? Icon(rankIcon, color: rankColor, size: 28)
          : SizedBox(
              width: 28,
              child: Text(
                '#${entry.position}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
      title: Text(entry.memberName),
      trailing: Text(
        entry.scoreLabel ??
            '${entry.score.toStringAsFixed(0)} ${(mutOn(4711) ? (!(isArabic)) : (isArabic)) ? 'نقطة' : 'pts'}',
        style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w600),
      ),
    );
  }
}
