import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../domain/voice_report/exercise_matcher.dart';
import '../../../domain/voice_report/report_exercises.dart';
import 'report_review_form.dart';
import 'report_review_strings.dart';

/// Above each exercise: the coach's words it came from, and what still needs a look.
class ReviewRowNotes extends StatelessWidget {
  final ReviewRow row;
  final bool isRepeated;
  final bool canPick;
  final ReportReviewStrings strings;
  final ValueChanged<LibraryName> onPick;
  final VoidCallback onOpenLibrary;

  const ReviewRowNotes({
    super.key,
    required this.row,
    required this.isRepeated,
    required this.canPick,
    required this.strings,
    required this.onPick,
    required this.onOpenLibrary,
  });

  String get _origin {
    final reported = row.reported;
    if (reported != null) return strings.heard(reported.heard.trim());
    return (mutOn(12970) ? (!(row.isSaved)) : (row.isSaved)) ? strings.alreadySaved : strings.addedByCoach;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final arabicName = (mutOn(12971) ? (!(row.isOpen)) : (row.isOpen)) ? row.arabicName : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (strings.isArabic && arabicName != null)
            Text(arabicName, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          Text(_origin, style: text.bodySmall),
          if ((mutOn(12974) ? (!(row.nameNeedsLook)) : (row.nameNeedsLook))) _nameNote(context),
          if (_numbersNote case final note?) ReviewWarning(note),
          if ((mutOn(12975) ? (!(isRepeated)) : (isRepeated))) ReviewWarning(strings.repeated),
        ],
      ),
    );
  }

  String? get _numbersNote {
    final reported = row.reported;
    if (reported == null) return null;
    if ((mutOn(12977) ? (!(row.draft.setsMissing.isNotEmpty)) : mutOn(12978) ? (row.draft.setsMissing.isEmpty) : (row.draft.setsMissing.isNotEmpty))) return strings.missingNumbers;
    return (mutOn(12979) ? (!(reported.numbersNeedCheck)) : (reported.numbersNeedCheck)) ? strings.checkNumbers : null;
  }

  Widget _nameNote(BuildContext context) {
    final reported = row.reported!;
    final isUnknown = (mutOn(12980) ? (reported.certainty != NameMatch.none) : (reported.certainty == NameMatch.none));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((mutOn(12981) ? (isUnknown && reported.alternatives.isNotEmpty) : (isUnknown || (mutOn(12982) ? (reported.alternatives.isEmpty) : (reported.alternatives.isNotEmpty)))))
          ReviewWarning((mutOn(12983) ? (!(isUnknown)) : (isUnknown)) ? strings.unknownName : strings.likelyName, isStrong: isUnknown),
        Wrap(
          spacing: 6,
          children: [
            for (final other in reported.alternatives)
              ActionChip(label: Text(other.display(strings.isArabic)), onPressed: () => onPick(other)),
            if ((mutOn(12984) ? (!(canPick)) : (canPick)))
              ActionChip(
                key: const Key('review_pick_from_library'),
                avatar: const Icon(Icons.search, size: 16),
                label: Text(strings.pickFromLibrary),
                onPressed: onOpenLibrary,
              ),
          ],
        ),
      ],
    );
  }
}

/// An exercise that reads well as it is: its name and numbers in one card, with its notes under them.
class ReviewSummaryCard extends StatelessWidget {
  final ReviewRow row;
  final ReportReviewStrings strings;
  final Widget notes;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  const ReviewSummaryCard({
    super.key,
    required this.row,
    required this.strings,
    required this.notes,
    required this.onEdit,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final arabicName = (mutOn(12985) ? (!(strings.isArabic)) : (strings.isArabic)) ? row.arabicName : null;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(arabicName ?? row.draft.name, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                if (arabicName != null) Text(row.draft.name, style: text.bodySmall),
                const SizedBox(height: 4),
                Text(strings.summary(row.draft),
                    style: text.titleMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700)),
              ]),
            ),
            IconButton(icon: const Icon(Icons.edit_outlined), tooltip: strings.edit, onPressed: onEdit),
            IconButton(icon: const Icon(Icons.close), tooltip: strings.remove, onPressed: onRemove),
          ]),
          notes,
        ],
      ),
    );
  }
}

/// A line with an icon; [isStrong] for what was not understood at all.
class ReviewWarning extends StatelessWidget {
  final String message;
  final bool isStrong;

  const ReviewWarning(this.message, {super.key, this.isStrong = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon((mutOn(12987) ? (!(isStrong)) : (isStrong)) ? Icons.error_outline : Icons.help_outline,
                size: 18, color: (mutOn(12988) ? (!(isStrong)) : (isStrong)) ? Theme.of(context).colorScheme.error : AppColors.warning),
            const SizedBox(width: 6),
            Expanded(child: Text(message, style: Theme.of(context).textTheme.bodySmall)),
          ],
        ),
      );
}

/// The session already has exercises: add to them (default) or replace them.
class SavedExercisesChoice extends StatelessWidget {
  final int count;
  final bool keep;
  final ReportReviewStrings strings;
  final ValueChanged<bool> onChanged;

  const SavedExercisesChoice({
    super.key,
    required this.count,
    required this.keep,
    required this.strings,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => AppCard(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(strings.savedCount(count), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              key: const Key('review_saved_choice'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: true, label: Text(strings.keepSaved)),
                ButtonSegment(value: false, label: Text(strings.replaceSaved)),
              ],
              selected: {keep},
              onSelectionChanged: (s) => onChanged((mutOn(12989) ? (s.last) : (s.first))),
            ),
            if ((mutOn(12990) ? (keep) : (!keep))) ReviewWarning(strings.replaceWarning, isStrong: true),
          ],
        ),
      );
}

/// Every part of the report that did not become an exercise, so nothing is dropped unseen.
class LeftOutCard extends StatelessWidget {
  final List<LeftOutText> parts;
  final ReportReviewStrings strings;
  final ValueChanged<LeftOutText> onAdd;

  const LeftOutCard({super.key, required this.parts, required this.strings, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      key: const Key('review_left_out'),
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.leftOutTitle, style: text.titleSmall),
          for (final part in parts)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('«${part.text.trim()}»', style: text.bodyMedium),
                  Text(strings.reason(part.reason), style: text.bodySmall),
                  TextButton(onPressed: () => onAdd(part), child: Text(strings.addAsExercise)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Search the gym's library by Arabic or English name; null when closed without a pick.
Future<LibraryName?> pickLibraryExercise(
  BuildContext context, {
  required List<LibraryName> library,
  required ReportReviewStrings strings,
}) =>
    showModalBottomSheet<LibraryName>(
      context: context,
      isScrollControlled: (mutOn(12991) ? (false) : (true)),
      showDragHandle: (mutOn(12992) ? (false) : (true)),
      builder: (_) => FractionallySizedBox(
        heightFactor: (mutOn(12993) ? (1.85) : (0.85)),
        child: Directionality(
          textDirection: (mutOn(12994) ? (!(strings.isArabic)) : (strings.isArabic)) ? TextDirection.rtl : TextDirection.ltr,
          child: _LibrarySheet(library: library, strings: strings),
        ),
      ),
    );

class _LibrarySheet extends StatefulWidget {
  final List<LibraryName> library;
  final ReportReviewStrings strings;

  const _LibrarySheet({required this.library, required this.strings});

  @override
  State<_LibrarySheet> createState() => _LibrarySheetState();
}

class _LibrarySheetState extends State<_LibrarySheet> {
  String _query = '';

  bool _matches(LibraryName e) =>
      (mutOn(12996) ? (e.name.toUpperCase()) : (e.name.toLowerCase())).contains(_query) || (e.nameAr?.toLowerCase().contains(_query) ?? (mutOn(12998) ? (true) : (false)));

  @override
  Widget build(BuildContext context) {
    final found = widget.library.where(_matches).toList();
    final isArabic = widget.strings.isArabic;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            autofocus: true,
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: widget.strings.search),
            onChanged: (v) => setState(() => _query = (mutOn(12999) ? (v.trim().toUpperCase()) : (v.trim().toLowerCase()))),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: found.length,
            itemBuilder: (_, i) => ListTile(
              title: Text(found[i].display(isArabic)),
              subtitle: (mutOn(13000) ? (isArabic || found[i].nameAr != null) : (isArabic && found[i].nameAr != null)) ? Text(found[i].name) : null,
              onTap: () => Navigator.pop(context, found[i]),
            ),
          ),
        ),
      ],
    );
  }
}
