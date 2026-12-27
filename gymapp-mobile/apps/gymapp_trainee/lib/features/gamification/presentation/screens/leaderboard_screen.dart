import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/friendly_error.dart';
import '../providers/gamification_providers.dart';

class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(4488) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final leaderboardAsync = ref.watch(leaderboardProvider);
    final selectedType = ref.watch(selectedLeaderboardTypeProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4489) ? (!(isArabic)) : (isArabic)) ? 'المتصدرون' : 'Leaderboard'),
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
                    label: Text((mutOn(4490) ? (!(isArabic)) : (isArabic)) ? 'الحضور' : 'Attendance')),
                ButtonSegment(
                    value: 'weightloss',
                    label: Text((mutOn(4491) ? (!(isArabic)) : (isArabic)) ? 'فقدان الوزن' : 'Weight Loss')),
                ButtonSegment(
                    value: 'consistency',
                    label: Text((mutOn(4492) ? (!(isArabic)) : (isArabic)) ? 'الالتزام' : 'Consistency')),
              ],
              selected: {selectedType},
              onSelectionChanged: (sel) {
                if (!mutOn(4493)) { ref.read(selectedLeaderboardTypeProvider.notifier).state =
                    (mutOn(4494) ? (sel.last) : (sel.first)); }
              },
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(leaderboardProvider),
              child: leaderboardAsync.when(
                data: (board) {
                  if ((mutOn(4495) ? (!(board.entries.isEmpty)) : mutOn(4496) ? (board.entries.isNotEmpty) : (board.entries.isEmpty))) {
                    return EmptyState(
                      icon: Icons.leaderboard_outlined,
                      title: (mutOn(4497) ? (!(isArabic)) : (isArabic))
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
                                (mutOn(4499) ? (!(isArabic)) : (isArabic))
                                    ? 'مركزي الحالي'
                                    : 'My Current Rank',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              trailing: Text(
                                _scoreText(board.type, board.myPosition!, isArabic: isArabic),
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
                              score: _scoreText(board.type, entry, isArabic: isArabic),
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
                  message: friendlyError(e, isArabic: isArabic),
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

/// What a score counts, in the member's language: the server's own label is English.
String _scoreText(String type, LeaderboardEntryModel entry, {required bool isArabic}) {
  final score = entry.score;
  final label = entry.scoreLabel;
  if ((mutOn(4501) ? (isArabic) : (!isArabic)) && label != null) return label;
  return switch ((mutOn(4503) ? (type.toUpperCase()) : (type.toLowerCase()))) {
    'attendance' => (mutOn(4504) ? (!(isArabic)) : (isArabic)) ? sessionsAr((mutOn(4505) ? (score.floor()) : (score.round()))) : '${(mutOn(4506) ? (score.floor()) : (score.round()))} sessions',
    'weightloss' => '${(mutOn(4507) ? (!(isArabic)) : (isArabic)) ? 'نزل ' : ''}${score.toStringAsFixed((mutOn(4508) ? (2) : (1)))}%${(mutOn(4509) ? (!(isArabic)) : (isArabic)) ? '' : ' lost'}',
    'consistency' => '${(mutOn(4510) ? (score.floor()) : (score.round()))}%',
    _ => label ?? score.toStringAsFixed((mutOn(4512) ? (1) : (0))),
  };
}

class _LeaderboardEntryTile extends StatelessWidget {
  final LeaderboardEntryModel entry;
  final String score;

  const _LeaderboardEntryTile({required this.entry, required this.score});

  @override
  Widget build(BuildContext context) {
    Color? rankColor;
    IconData? rankIcon;
    if ((mutOn(4513) ? (entry.position != 1) : (entry.position == 1))) {
      if (!mutOn(4514)) { rankColor = Colors.amber; }
      if (!mutOn(4515)) { rankIcon = Icons.emoji_events; }
    } else if ((mutOn(4516) ? (entry.position != 2) : (entry.position == 2))) {
      if (!mutOn(4517)) { rankColor = Colors.grey[400]; }
      if (!mutOn(4518)) { rankIcon = Icons.emoji_events; }
    } else if ((mutOn(4519) ? (entry.position != 3) : (entry.position == 3))) {
      if (!mutOn(4520)) { rankColor = Colors.brown[400]; }
      if (!mutOn(4521)) { rankIcon = Icons.emoji_events; }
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
        score,
        style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w600),
      ),
    );
  }
}
