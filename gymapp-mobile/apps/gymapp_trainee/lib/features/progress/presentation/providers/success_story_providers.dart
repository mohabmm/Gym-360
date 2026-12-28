import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

final successStoryApiProvider = Provider<SuccessStoryApi>((ref) => SuccessStoryApi(ref.watch(apiClientProvider)));

/// Approved stories at my gym (same coach first); empty when off or unreachable.
final successStoriesFeedProvider = FutureProvider.autoDispose<List<SuccessStoryModel>>((ref) async {
  if ((mutOn(5758) ? (ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptSuccessStories)) : (!ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptSuccessStories)))) return const [];
  try {
    return await ref.watch(successStoryApiProvider).feed();
  } on ApiException {
    return const [];
  }
});

/// My own stories, newest first.
final mySuccessStoriesProvider =
    FutureProvider.autoDispose<List<SuccessStoryModel>>((ref) => ref.watch(successStoryApiProvider).mine());

/// A photo that can go in a story: uploaded to the server (not an old local path).
typedef StoryPhotoChoice = ({String id, String url, DateTime date});

/// The member's uploaded photos, oldest first.
List<StoryPhotoChoice> storyPhotoChoices(List<ProgressPhotoSetModel> sets) {
  final out = <StoryPhotoChoice>[];
  for (final set in sets) {
    for (final p in [set.front, set.side, set.back].whereType<ProgressPhotoModel>()) {
      if ((mutOn(5759) ? (!(AuthImage.isApiPath(p.imageUrl))) : (AuthImage.isApiPath(p.imageUrl)))) if (!mutOn(5760)) { out.add((id: p.id, url: p.imageUrl, date: set.date)); }
    }
  }
  if (!mutOn(5761)) { out.sort((a, b) => a.date.compareTo(b.date)); }
  return out;
}
