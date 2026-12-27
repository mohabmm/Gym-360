import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/friendly_error.dart';
import '../../../../core/providers.dart';
import '../providers/progress_providers.dart';
import '../providers/success_story_providers.dart';
import '../widgets/add_progress_photo.dart';

/// pt.success_stories: the member adds the photos they still miss, picks which is before and which
/// is after, agrees to the consent and sends it for staff review. Shows their current story (with withdraw) when they have one.
class ShareMyStoryScreen extends ConsumerStatefulWidget {
  const ShareMyStoryScreen({super.key});

  @override
  ConsumerState<ShareMyStoryScreen> createState() => _ShareMyStoryScreenState();
}

class _ShareMyStoryScreenState extends ConsumerState<ShareMyStoryScreen> {
  StoryPhotoChoice? _before;
  StoryPhotoChoice? _after;
  bool _anonymous = false;
  bool _agreed = false;
  bool _busy = false;

  SuccessStoryStrings get _s => SuccessStoryStrings(Localizations.localeOf(context).languageCode == 'ar');

  bool get _ready => _before != null && _after != null && _agreed && !_busy;

  // One photo can't be both: picked on the other side, it moves there.
  void _pickBefore(StoryPhotoChoice photo) => setState(() {
        _before = photo;
        if (_after?.id == photo.id) _after = null;
      });

  void _pickAfter(StoryPhotoChoice photo) => setState(() {
        _after = photo;
        if (_before?.id == photo.id) _before = null;
      });

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(successStoryApiProvider).submit(
            beforePhotoId: _before!.id,
            afterPhotoId: _after!.id,
            anonymous: _anonymous,
            consentText: _s.consent,
          );
      ref.invalidate(mySuccessStoriesProvider);
      messenger.showSnackBar(SnackBar(content: Text(_s.submitted)));
    } on ApiException {
      messenger.showSnackBar(SnackBar(content: Text(_s.failed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _withdraw(SuccessStoryModel story) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(successStoryApiProvider).withdraw(story.id);
      ref.invalidate(mySuccessStoriesProvider);
      ref.invalidate(successStoriesFeedProvider);
      messenger.showSnackBar(SnackBar(content: Text(_s.withdrawn)));
    } on ApiException {
      messenger.showSnackBar(SnackBar(content: Text(_s.failed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final mine = ref.watch(mySuccessStoriesProvider).valueOrNull ?? const <SuccessStoryModel>[];
    final live = mine.where((x) => x.isLive).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(s.shareTitle)),
      body: TabletBody(child: live != null
          ? ListView(padding: const EdgeInsets.all(16), children: [
              Text(s.myStory, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              BeforeAfterTile(
                story: live,
                client: ref.read(apiClientProvider),
                strings: s,
                footer: Row(children: [
                  Expanded(child: Text(s.status(live.status), key: const Key('my_story_status'))),
                  TextButton(onPressed: () => _withdraw(live), child: Text(s.withdraw)),
                ]),
              ),
            ])
          : ref.watch(progressPhotosProvider).when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => AppErrorWidget(
                  message: friendlyError(error, isArabic: s.isArabic),
                  onRetry: () => ref.invalidate(progressPhotosProvider),
                ),
                data: (sets) => _photosPart(storyPhotoChoices(sets), rejected: mine.firstOrNull?.status == SuccessStoryStatus.rejected),
              )),
    );
  }

  /// The photos the story still misses, or the story to fill in.
  Widget _photosPart(List<StoryPhotoChoice> photos, {required bool rejected}) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (rejected) ...[_Note(icon: Icons.info_outline, text: _s.lastRejected), const SizedBox(height: 12)],
          if (photos.length < 2)
            _PhotosToGo(missing: 2 - photos.length, strings: _s, onAdd: () => addProgressPhoto(context, ref))
          else
            ..._form(photos),
          const SizedBox(height: 16),
          _Note(icon: Icons.lock_outline, text: _s.onlyYou),
        ],
      );

  List<Widget> _form(List<StoryPhotoChoice> photos) {
    final s = _s;
    return [
      Text(s.shareIntro),
      const SizedBox(height: 16),
      Text(s.pickBefore, style: Theme.of(context).textTheme.titleSmall),
      _PhotoStrip(key: const Key('before_photos'), photos: photos, selected: _before, onPick: _pickBefore),
      const SizedBox(height: 12),
      Text(s.pickAfter, style: Theme.of(context).textTheme.titleSmall),
      _PhotoStrip(key: const Key('after_photos'), photos: photos, selected: _after, onPick: _pickAfter),
      const SizedBox(height: 12),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(s.anonymous),
        subtitle: Text(s.anonymousHint),
        value: _anonymous,
        onChanged: (v) => setState(() => _anonymous = v),
      ),
      CheckboxListTile(
        key: const Key('story_consent'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(s.consent),
        value: _agreed,
        onChanged: (v) => setState(() => _agreed = v ?? false),
      ),
      const SizedBox(height: 12),
      FilledButton(
        key: const Key('story_submit'),
        onPressed: _ready ? _submit : null,
        child: _busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(s.submit),
      ),
    ];
  }
}

/// Fewer than two photos: how many are missing, and the button that adds the next one.
class _PhotosToGo extends StatelessWidget {
  final int missing;
  final SuccessStoryStrings strings;
  final VoidCallback onAdd;

  const _PhotosToGo({required this.missing, required this.strings, required this.onAdd});

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.photo_library_outlined,
        title: strings.photosToGo(missing),
        subtitle: strings.addHint,
        actionLabel: missing == 2 ? strings.addBefore : strings.addAfter,
        onAction: onAdd,
      );
}

/// A quiet line with an icon: who sees the photos, what became of the last story.
class _Note extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Note({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: context.mutedText),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.mutedText))),
      ]);
}

class _PhotoStrip extends ConsumerWidget {
  final List<StoryPhotoChoice> photos;
  final StoryPhotoChoice? selected;
  final ValueChanged<StoryPhotoChoice> onPick;

  const _PhotoStrip({super.key, required this.photos, required this.selected, required this.onPick});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final locale = Localizations.localeOf(context).languageCode;
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: photos.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final p = photos[i];
          final isSelected = selected?.id == p.id;
          return GestureDetector(
            onTap: () => onPick(p),
            child: Column(children: [
              Container(
                width: 84,
                height: 92,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: isSelected ? primary : Colors.transparent, width: 3),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: AuthImage(client: ref.read(apiClientProvider), url: p.url),
                ),
              ),
              const SizedBox(height: 4),
              Text(MaterialLocalizations.of(context).formatShortMonthDay(p.date),
                  style: Theme.of(context).textTheme.labelSmall, locale: Locale(locale)),
            ]),
          );
        },
      ),
    );
  }
}
