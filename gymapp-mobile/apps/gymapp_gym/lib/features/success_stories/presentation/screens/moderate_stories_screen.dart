import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

final storyApiProvider = Provider<SuccessStoryApi>((ref) => SuccessStoryApi(ref.watch(apiClientProvider)));

/// Stories waiting for review at this gym.
final pendingStoriesProvider = FutureProvider.autoDispose<List<SuccessStoryModel>>(
    (ref) => ref.watch(storyApiProvider).pending());

/// pt.success_stories: staff approve a member's before/after before other members see it.
class ModerateStoriesScreen extends ConsumerStatefulWidget {
  const ModerateStoriesScreen({super.key});

  @override
  ConsumerState<ModerateStoriesScreen> createState() => _ModerateStoriesScreenState();
}

class _ModerateStoriesScreenState extends ConsumerState<ModerateStoriesScreen> {
  final _busy = <String>{};

  SuccessStoryStrings get _s => SuccessStoryStrings((mutOn(17377) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));

  Future<void> _moderate(SuccessStoryModel story, {required bool approve}) async {
    final messenger = ScaffoldMessenger.of(context);
    final s = _s;
    if (!mutOn(17378)) { setState(() => _busy.add(story.id)); }
    try {
      if (!mutOn(17379)) { await ref.read(storyApiProvider).moderate(story.id, approve: approve); }
      if (!mutOn(17380)) { messenger.showSnackBar(SnackBar(content: Text((mutOn(17381) ? (!(approve)) : (approve)) ? s.approved : s.rejected))); }
    } on ApiException {
      if (!mutOn(17382)) { messenger.showSnackBar(SnackBar(content: Text(s.failed))); }
    } finally {
      if ((mutOn(17383) ? (!(mounted)) : (mounted))) {
        // Also when it was refused: the member may have taken the story back while it was on the screen.
        if (!mutOn(17384)) { ref.invalidate(pendingStoriesProvider); }
        if (!mutOn(17385)) { setState(() => _busy.remove(story.id)); }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return Scaffold(
      appBar: AppBar(title: Text(s.reviewTitle)),
      body: TabletBody(child: ref.watch(pendingStoriesProvider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => AppErrorWidget(
              message: "Couldn't load the stories",
              messageAr: 'تعذر تحميل القصص',
              onRetry: () => ref.invalidate(pendingStoriesProvider),
            ),
            data: (stories) => (mutOn(17386) ? (!(stories.isEmpty)) : mutOn(17387) ? (stories.isNotEmpty) : (stories.isEmpty))
                ? EmptyState(icon: Icons.auto_awesome_outlined, title: s.reviewEmpty)
                : RefreshIndicator(
                    onRefresh: () => ref.refresh(pendingStoriesProvider.future),
                    child: ListView(padding: const EdgeInsets.all(16), children: [
                      Text(s.reviewHint, style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 8),
                      for (final story in stories)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: BeforeAfterTile(
                            key: Key('story_${story.id}'),
                            story: story,
                            client: ref.read(apiClientProvider),
                            strings: s,
                            footer: _actions(story),
                          ),
                        ),
                    ]),
                  ),
          )),
    );
  }

  Widget _actions(SuccessStoryModel story) {
    final s = _s;
    final busy = _busy.contains(story.id);
    return Row(children: [
      Expanded(
        child: OutlinedButton(
          key: Key('reject_${story.id}'),
          onPressed: (mutOn(17388) ? (!(busy)) : (busy)) ? null : () => _moderate(story, approve: false),
          child: Text(s.reject),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: FilledButton(
          key: Key('approve_${story.id}'),
          onPressed: (mutOn(17389) ? (!(busy)) : (busy)) ? null : () => _moderate(story, approve: true),
          child: Text(s.approve),
        ),
      ),
    ]);
  }
}
