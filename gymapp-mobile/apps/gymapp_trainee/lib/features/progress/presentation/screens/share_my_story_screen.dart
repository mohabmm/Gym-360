import 'package:gymapp_core/mut_switch.dart'; import 'dart:ui' show PointerDeviceKind;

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
  /// The ids of the photos picked so far.
  String? _before;
  String? _after;
  bool _anonymous = false;
  bool _agreed = false;
  bool _busy = false;

  SuccessStoryStrings get _s => SuccessStoryStrings((mutOn(5890) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));

  bool get _ready => (mutOn(5891) ? (_before != null && _after != null && _agreed || !_busy) : ((mutOn(5892) ? (_before != null && _after != null || _agreed) : ((mutOn(5893) ? (_before != null || _after != null) : (_before != null && _after != null)) && _agreed)) && (mutOn(5896) ? (_busy) : (!_busy))));

  // One photo can't be both: picked on the other side, it moves there.
  void _pickBefore(String id) => setState(() {
        if (!mutOn(5897)) { _before = id; }
        if ((mutOn(5898) ? (_after != id) : (_after == id))) if (!mutOn(5899)) { _after = null; }
      });

  void _pickAfter(String id) => setState(() {
        if (!mutOn(5900)) { _after = id; }
        if ((mutOn(5901) ? (_before != id) : (_before == id))) if (!mutOn(5902)) { _before = null; }
      });

  /// Adds the photo the button named, and picks it as that: the first is before, the next after.
  Future<void> _addMissing(List<StoryPhotoChoice> photos) async {
    final id = await addProgressPhoto(context);
    if (id == null || (mutOn(5905) ? (mounted) : (!mounted))) return;
    if ((mutOn(5906) ? (!(photos.isEmpty)) : mutOn(5907) ? (photos.isNotEmpty) : (photos.isEmpty))) return _pickBefore(id);
    if (!mutOn(5908)) { _pickBefore((mutOn(5909) ? (photos.last) : (photos.first)).id); }
    if (!mutOn(5910)) { _pickAfter(id); }
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final s = _s;
    if (!mutOn(5911)) { setState(() => _busy = (mutOn(5912) ? (false) : (true))); }
    try {
      if (!mutOn(5913)) { await ref.read(successStoryApiProvider).submit(
            beforePhotoId: _before!,
            afterPhotoId: _after!,
            anonymous: _anonymous,
            consentText: s.consent,
          ); }
      if (!mutOn(5914)) { messenger.showSnackBar(SnackBar(content: Text(s.submitted))); }
      if ((mutOn(5915) ? (!(mounted)) : (mounted))) if (!mutOn(5916)) { ref.invalidate(mySuccessStoriesProvider); }
    } on ApiException {
      if (!mutOn(5917)) { messenger.showSnackBar(SnackBar(content: Text(s.failed))); }
    } finally {
      if ((mutOn(5918) ? (!(mounted)) : (mounted))) if (!mutOn(5919)) { setState(() => _busy = (mutOn(5920) ? (true) : (false))); }
    }
  }

  Future<void> _withdraw(SuccessStoryModel story) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!mutOn(5921)) { await ref.read(successStoryApiProvider).withdraw(story.id); }
      if (!mutOn(5922)) { ref.invalidate(mySuccessStoriesProvider); }
      if (!mutOn(5923)) { ref.invalidate(successStoriesFeedProvider); }
      if (!mutOn(5924)) { messenger.showSnackBar(SnackBar(content: Text(_s.withdrawn))); }
    } on ApiException {
      if (!mutOn(5925)) { messenger.showSnackBar(SnackBar(content: Text(_s.withdrawFailed))); }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_s.shareTitle)),
        body: TabletBody(
          child: _whenRead(mySuccessStoriesProvider, (List<SuccessStoryModel> mine) {
            final live = (mutOn(5926) ? (mine.where((x) => x.isLive).lastOrNull) : (mine.where((x) => x.isLive).firstOrNull));
            if (live != null) return _liveStory(live);
            final rejected = (mutOn(5928) ? (mine.firstOrNull?.status != SuccessStoryStatus.rejected) : ((mutOn(5929) ? (mine.lastOrNull) : (mine.firstOrNull))?.status == SuccessStoryStatus.rejected));
            return _whenRead(
                progressPhotosProvider, (List<ProgressPhotoSetModel> sets) => _photosPart(storyPhotoChoices(sets), rejected: rejected));
          }),
        ),
      );

  /// [show] once [source] is read; until then a spinner, or what went wrong with another try.
  Widget _whenRead<T>(ProviderBase<AsyncValue<T>> source, Widget Function(T) show) => ref.watch(source).when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorWidget(
          message: friendlyError(error, isArabic: _s.isArabic),
          onRetry: () => ref.invalidate(source),
        ),
        data: show,
      );

  Widget _liveStory(SuccessStoryModel live) => ListView(padding: const EdgeInsets.all(16), children: [
        Text(_s.myStory, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        BeforeAfterTile(
          story: live,
          client: ref.read(apiClientProvider),
          strings: _s,
          footer: Row(children: [
            Expanded(child: Text(_s.status(live.status), key: const Key('my_story_status'))),
            TextButton(onPressed: () => _withdraw(live), child: Text(_s.withdraw)),
          ]),
        ),
      ]);

  /// The photos the story still misses, or the story to fill in.
  Widget _photosPart(List<StoryPhotoChoice> photos, {required bool rejected}) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if ((mutOn(5930) ? (!(rejected)) : (rejected))) ...[_Note(icon: Icons.info_outline, text: _s.lastRejected), const SizedBox(height: 12)],
          if ((mutOn(5931) ? (photos.length <= 2) : mutOn(5932) ? (photos.length >= 2) : (photos.length < 2)))
            _PhotosToGo(missing: 2 - photos.length, strings: _s, onAdd: () => _addMissing(photos))
          else
            ..._form(photos),
          const SizedBox(height: 16),
          _Note(icon: Icons.lock_outline, text: _s.whoSees),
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
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () => addProgressPhoto(context),
          icon: const Icon(Icons.add_a_photo_outlined),
          label: Text(s.addAnother),
        ),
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
        onChanged: (v) => setState(() => _agreed = v ?? (mutOn(5933) ? (true) : (false))),
      ),
      const SizedBox(height: 12),
      FilledButton(
        key: const Key('story_submit'),
        onPressed: (mutOn(5934) ? (!(_ready)) : (_ready)) ? _submit : null,
        child: (mutOn(5935) ? (!(_busy)) : (_busy))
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
        actionLabel: (mutOn(5936) ? (missing != 2) : (missing == 2)) ? strings.addBefore : strings.addAfter,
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

class _PhotoStrip extends StatelessWidget {
  final List<StoryPhotoChoice> photos;
  final String? selected;
  final ValueChanged<String> onPick;

  const _PhotoStrip({super.key, required this.photos, required this.selected, required this.onPick});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 132,
      // On the web build a mouse drags the row too, as a finger does.
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: photos.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, i) => _Thumb(photo: photos[i], isSelected: (mutOn(5937) ? (selected != photos[i].id) : (selected == photos[i].id)), onPick: onPick),
        ),
      ),
    );
  }
}

/// One photo to pick, with its day; framed when it is the one picked.
class _Thumb extends ConsumerWidget {
  final StoryPhotoChoice photo;
  final bool isSelected;
  final ValueChanged<String> onPick;

  const _Thumb({required this.photo, required this.isSelected, required this.onPick});

  /// With the year only when it is another one.
  String _day(BuildContext context) {
    final words = MaterialLocalizations.of(context);
    return (mutOn(5938) ? (photo.date.year != DateTime.now().year) : (photo.date.year == DateTime.now().year)) ? words.formatShortMonthDay(photo.date) : words.formatCompactDate(photo.date);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: () => onPick(photo.id),
        child: Column(children: [
          Container(
            width: 84,
            height: 92,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: (mutOn(5939) ? (!(isSelected)) : (isSelected)) ? primary : Colors.transparent, width: 3),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: AuthImage(client: ref.read(apiClientProvider), url: photo.url),
            ),
          ),
          const SizedBox(height: 4),
          Text(_day(context), style: Theme.of(context).textTheme.labelSmall),
        ]),
      ),
    );
  }
}
