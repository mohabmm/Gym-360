import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/voice_report/exercise_matcher.dart';
import '../../../domain/voice_report/library_names.dart';
import '../report_exercises/report_exercises_providers.dart';
import 'exercise_row_draft.dart';

/// The library read once for the names the coach types.
final libraryNamesProvider = Provider.autoDispose<LibraryNames>(
    (ref) => LibraryNames(ref.watch(gymExerciseLibraryProvider).valueOrNull ?? const []));

/// Under a name typed by hand: the library's own exercise, so one exercise keeps one name and the
/// client's progress in it stays in one line. Nothing while the name is the library's already.
class LibraryNameSuggestions extends ConsumerWidget {
  final ExerciseRowDraft draft;
  final bool isArabic;
  final ValueChanged<LibraryName> onPick;

  const LibraryNameSuggestions({super.key, required this.draft, required this.isArabic, required this.onPick});

  static const _shown = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (draft.isFromLibrary || draft.name.trim().isEmpty) return const SizedBox.shrink();
    final names = ref.watch(libraryNamesProvider).suggest(draft.name);
    if (names.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 8, end: 8),
      child: Wrap(
        key: const ValueKey('library-suggestions'),
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(isArabic ? 'من المكتبة:' : 'From the library:', style: Theme.of(context).textTheme.bodySmall),
          for (final name in names.take(_shown))
            ActionChip(label: Text(name.display(isArabic)), onPressed: () => onPick(name)),
        ],
      ),
    );
  }
}
