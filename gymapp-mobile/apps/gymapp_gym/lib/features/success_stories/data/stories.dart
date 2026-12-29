import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';

final storyApiProvider = Provider<SuccessStoryApi>((ref) => SuccessStoryApi(ref.watch(apiClientProvider)));

/// Stories waiting for review at this gym.
final pendingStoriesProvider =
    FutureProvider.autoDispose<List<SuccessStoryModel>>((ref) => ref.watch(storyApiProvider).pending());

/// Stories the members see now, the newest first.
final shownStoriesProvider =
    FutureProvider.autoDispose<List<SuccessStoryModel>>((ref) => ref.watch(storyApiProvider).feed());
