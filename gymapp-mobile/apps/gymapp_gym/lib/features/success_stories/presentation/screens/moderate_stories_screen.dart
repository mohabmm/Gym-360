import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/providers.dart';
import '../../data/stories.dart';
import '../widgets/story_answer_question.dart';

export '../../data/stories.dart';

/// pt.success_stories: the owner or a manager approve a member's before/after before other members
/// see it, and take down one that is shown.
class ModerateStoriesScreen extends ConsumerStatefulWidget {
  const ModerateStoriesScreen({super.key});

  @override
  ConsumerState<ModerateStoriesScreen> createState() => _ModerateStoriesScreenState();
}

class _ModerateStoriesScreenState extends ConsumerState<ModerateStoriesScreen> {
  final _busy = <String>{};

  SuccessStoryStrings get _s => SuccessStoryStrings(Localizations.localeOf(context).languageCode == 'ar');

  Future<void> _approve(SuccessStoryModel story) =>
      _answer(story, _s.approved, (api) => api.moderate(story.id, approve: true));

  Future<void> _reject(SuccessStoryModel story) async {
    final said = _s.rejected;
    final reason = await askWhyNotShown(context, isShown: false);
    if (reason == null || !mounted) return;
    await _answer(story, said, (api) => api.moderate(story.id, approve: false, reason: reason));
  }

  Future<void> _takeDown(SuccessStoryModel story) async {
    final said = _s.takenDown;
    final reason = await askWhyNotShown(context, isShown: true);
    if (reason == null || !mounted) return;
    await _answer(story, said, (api) => api.takeDown(story.id, reason: reason));
  }

  Future<void> _answer(SuccessStoryModel story, String said, Future<void> Function(SuccessStoryApi api) send) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = _s.failed;
    setState(() => _busy.add(story.id));
    try {
      await send(ref.read(storyApiProvider));
      messenger.showSnackBar(SnackBar(content: Text(said)));
    } on ApiException {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) {
        // Also when it was refused: the member may have taken the story back while it was on the screen.
        _readAgain();
        setState(() => _busy.remove(story.id));
      }
    }
  }

  void _readAgain() => ref
    ..invalidate(pendingStoriesProvider)
    ..invalidate(shownStoriesProvider);

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return Scaffold(
      appBar: AppBar(title: Text(s.reviewTitle)),
      body: TabletBody(child: ref.watch(pendingStoriesProvider).when(
            skipLoadingOnReload: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => AppErrorWidget(
              message: "Couldn't load the stories",
              messageAr: 'تعذر تحميل القصص',
              onRetry: _readAgain,
            ),
            data: (waiting) => _page(waiting, ref.watch(shownStoriesProvider)),
          )),
    );
  }

  Widget _page(List<SuccessStoryModel> waiting, AsyncValue<List<SuccessStoryModel>> shown) {
    final s = _s;
    final live = shown.valueOrNull ?? const <SuccessStoryModel>[];
    if (waiting.isEmpty && live.isEmpty && !shown.hasError) {
      return EmptyState(icon: Icons.auto_awesome_outlined, title: s.reviewEmpty);
    }
    return RefreshIndicator(
      onRefresh: () async => _readAgain(),
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Text(waiting.isEmpty ? s.reviewEmpty : s.reviewHint, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        for (final story in waiting) _tile(story, _answers(story)),
        if (live.isNotEmpty) DeskSectionLabel(s.shownNow),
        for (final story in live) _tile(story, _takeDownButton(story)),
        if (shown.hasError) DeskLoadFailed(s.shownNotLoaded, onRetry: _readAgain),
      ]),
    );
  }

  Widget _tile(SuccessStoryModel story, Widget footer) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: BeforeAfterTile(
          key: Key('story_${story.id}'),
          story: story,
          client: ref.read(apiClientProvider),
          strings: _s,
          footer: footer,
        ),
      );

  Widget _takeDownButton(SuccessStoryModel story) => SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          key: Key('take_down_${story.id}'),
          onPressed: _busy.contains(story.id) ? null : () => _takeDown(story),
          child: Text(_s.takeDown),
        ),
      );

  Widget _answers(SuccessStoryModel story) {
    final s = _s;
    final busy = _busy.contains(story.id);
    return Row(children: [
      Expanded(
        child: OutlinedButton(
          key: Key('reject_${story.id}'),
          onPressed: busy ? null : () => _reject(story),
          child: Text(s.reject),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: FilledButton(
          key: Key('approve_${story.id}'),
          onPressed: busy ? null : () => _approve(story),
          child: Text(s.approve),
        ),
      ),
    ]);
  }
}
