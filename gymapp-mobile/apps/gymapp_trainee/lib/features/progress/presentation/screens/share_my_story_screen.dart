import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../providers/progress_providers.dart';
import '../providers/success_story_providers.dart';

/// pt.success_stories: the member picks a before and an after photo, agrees to the consent and
/// sends it for staff review. Shows their current story (with withdraw) when they have one.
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

  SuccessStoryStrings get _s => SuccessStoryStrings((mutOn(6124) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));

  bool get _ready => (mutOn(6125) ? (_before != null && _after != null && _agreed && !_busy || storyPhotosFarEnough(_before!, _after!)) : ((mutOn(6126) ? (_before != null && _after != null && _agreed || !_busy) : ((mutOn(6127) ? (_before != null && _after != null || _agreed) : ((mutOn(6128) ? (_before != null || _after != null) : (_before != null && _after != null)) && _agreed)) && (mutOn(6131) ? (_busy) : (!_busy)))) && storyPhotosFarEnough(_before!, _after!)));

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!mutOn(6132)) { setState(() => _busy = (mutOn(6133) ? (false) : (true))); }
    try {
      if (!mutOn(6134)) { await ref.read(successStoryApiProvider).submit(
            beforePhotoId: _before!.id,
            afterPhotoId: _after!.id,
            anonymous: _anonymous,
            consentText: _s.consent,
          ); }
      if (!mutOn(6135)) { ref.invalidate(mySuccessStoriesProvider); }
      if (!mutOn(6136)) { messenger.showSnackBar(SnackBar(content: Text(_s.submitted))); }
    } on ApiException {
      if (!mutOn(6137)) { messenger.showSnackBar(SnackBar(content: Text(_s.failed))); }
    } finally {
      if ((mutOn(6138) ? (!(mounted)) : (mounted))) if (!mutOn(6139)) { setState(() => _busy = (mutOn(6140) ? (true) : (false))); }
    }
  }

  Future<void> _withdraw(SuccessStoryModel story) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!mutOn(6141)) { await ref.read(successStoryApiProvider).withdraw(story.id); }
      if (!mutOn(6142)) { ref.invalidate(mySuccessStoriesProvider); }
      if (!mutOn(6143)) { ref.invalidate(successStoriesFeedProvider); }
      if (!mutOn(6144)) { messenger.showSnackBar(SnackBar(content: Text(_s.withdrawn))); }
    } on ApiException {
      if (!mutOn(6145)) { messenger.showSnackBar(SnackBar(content: Text(_s.failed))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final mine = ref.watch(mySuccessStoriesProvider).valueOrNull ?? const <SuccessStoryModel>[];
    final live = (mutOn(6146) ? (mine.where((x) => x.isLive).lastOrNull) : (mine.where((x) => x.isLive).firstOrNull));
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
                error: (_, __) => Center(child: Text(s.failed)),
                data: (sets) => _form(storyPhotoChoices(sets)),
              )),
    );
  }

  Widget _form(List<StoryPhotoChoice> photos) {
    final s = _s;
    final hasPair = (mutOn(6148) ? (photos.length >= 2 || storyPhotosFarEnough(photos.first, photos.last)) : ((mutOn(6149) ? (photos.length > 2) : mutOn(6150) ? (photos.length < 2) : (photos.length >= 2)) && storyPhotosFarEnough((mutOn(6151) ? (photos.last) : (photos.first)), (mutOn(6152) ? (photos.first) : (photos.last)))));
    if ((mutOn(6153) ? (hasPair) : (!hasPair))) {
      return EmptyState(icon: Icons.photo_library_outlined, title: s.shareTitle, subtitle: s.notEnoughPhotos);
    }
    final tooClose = (mutOn(6154) ? (_before != null && _after != null || !storyPhotosFarEnough(_before!, _after!)) : ((mutOn(6155) ? (_before != null || _after != null) : (_before != null && _after != null)) && (mutOn(6158) ? (storyPhotosFarEnough(_before!, _after!)) : (!storyPhotosFarEnough(_before!, _after!)))));
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(s.shareIntro),
      const SizedBox(height: 16),
      Text(s.pickBefore, style: Theme.of(context).textTheme.titleSmall),
      _PhotoStrip(photos: photos, selected: _before, onPick: (p) => setState(() => _before = p)),
      const SizedBox(height: 12),
      Text(s.pickAfter, style: Theme.of(context).textTheme.titleSmall),
      _PhotoStrip(photos: photos, selected: _after, onPick: (p) => setState(() => _after = p)),
      if ((mutOn(6159) ? (!(tooClose)) : (tooClose)))
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(s.tooClose, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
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
        onChanged: (v) => setState(() => _agreed = v ?? (mutOn(6160) ? (true) : (false))),
      ),
      const SizedBox(height: 12),
      FilledButton(
        key: const Key('story_submit'),
        onPressed: (mutOn(6161) ? (!(_ready)) : (_ready)) ? _submit : null,
        child: (mutOn(6162) ? (!(_busy)) : (_busy))
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(s.submit),
      ),
    ]);
  }
}

class _PhotoStrip extends ConsumerWidget {
  final List<StoryPhotoChoice> photos;
  final StoryPhotoChoice? selected;
  final ValueChanged<StoryPhotoChoice> onPick;

  const _PhotoStrip({required this.photos, required this.selected, required this.onPick});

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
          final isSelected = (mutOn(6163) ? (selected?.id != p.id) : (selected?.id == p.id));
          return GestureDetector(
            onTap: () => onPick(p),
            child: Column(children: [
              Container(
                width: 84,
                height: 92,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: (mutOn(6164) ? (!(isSelected)) : (isSelected)) ? primary : Colors.transparent, width: 3),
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
