import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../../core/unsaved_guard.dart';
import '../../../domain/voice_report/exercise_matcher.dart';
import '../exercises/exercise_progress_providers.dart';
import '../exercises/exercise_row_editor.dart';
import '../exercises/library_name_suggestions.dart';
import '../exercises/session_exercises_draft.dart';
import 'report_exercises_providers.dart';
import 'report_review_form.dart';
import 'report_review_strings.dart';
import 'report_review_widgets.dart';

/// pt.voice_session_log + pt.exercise_progress: the coach's voice report read into exercises. The
/// coach checks and fixes them here; only "confirm" saves them, and only then does the client see
/// them on the session, to read and not to log.
class ReportExercisesScreen extends ConsumerWidget {
  final String sessionId;

  const ReportExercisesScreen({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ReportReviewStrings(Localizations.localeOf(context).languageCode == 'ar');
    final review = ref.watch(reportReviewProvider(sessionId));
    return review.when(
      skipLoadingOnReload: true,
      loading: () => _frame(strings, const Center(child: CircularProgressIndicator())),
      error: (_, __) => _frame(
        strings,
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(strings.loadFailed, key: const Key('review_load_error')),
            TextButton(
              onPressed: () => ref
                ..invalidate(savedSessionExercisesProvider(sessionId))
                ..invalidate(reportReviewProvider(sessionId)),
              child: Text(strings.isArabic ? 'حاول تاني' : 'Try again'),
            ),
          ]),
        ),
      ),
      data: (r) => r == null
          ? _frame(strings, Center(child: Text(strings.noText)))
          : _ReviewForm(sessionId: sessionId, review: r, strings: strings),
    );
  }

  Widget _frame(ReportReviewStrings strings, Widget body) =>
      RtlScaffold(isArabic: strings.isArabic, appBar: AppBar(title: Text(strings.title)), body: body);
}

class _ReviewForm extends ConsumerStatefulWidget {
  final String sessionId;
  final ReportReview review;
  final ReportReviewStrings strings;

  const _ReviewForm({required this.sessionId, required this.review, required this.strings});

  @override
  ConsumerState<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends ConsumerState<_ReviewForm> with SavesOnce {
  late final ReportReviewForm _form = ReportReviewForm(widget.review);
  final _editorKeys = Expando<GlobalKey>();
  bool _showErrors = false;
  bool _hasChanges = false;

  ReportReviewStrings get _s => widget.strings;
  bool get _hasLibrary => widget.review.library.isNotEmpty;

  void _changed([VoidCallback? change]) => setState(() {
        change?.call();
        _hasChanges = true;
      });

  void _pick(ReviewRow row, LibraryName exercise) => _changed(() {
        row.pick(exercise);
        // The name field keeps its own text, so the editor is built again with the picked name.
        _editorKeys[row.draft] = GlobalKey();
      });

  Future<void> _openLibrary(ReviewRow row) async {
    final picked = await pickLibraryExercise(context, library: widget.review.library, strings: _s);
    if (picked != null && mounted) _pick(row, picked);
  }

  /// Marks what still blocks saving and brings the first incomplete exercise into view.
  bool _isBlocked(SessionExercisesDraft draft) {
    final invalid = draft.firstInvalid;
    if (invalid == null) return false;
    setState(() => _showErrors = true);
    _say(exerciseIssueMessage(invalid, isArabic: _s.isArabic));
    final at = _editorKeys[invalid]?.currentContext;
    if (at != null) Scrollable.ensureVisible(at, duration: const Duration(milliseconds: 300), alignment: 0.1);
    return true;
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<bool> _confirmsUnsure() async {
    final open = _form.attentionCount;
    if (open == 0) return true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_s.stillOpenTitle),
        content: Text(_s.stillOpenBody(open)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(_s.goBack)),
          FilledButton(
            key: const Key('review_confirm_anyway'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(_s.confirmAnyway),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _confirm() async {
    final draft = _form.draft;
    if (_isBlocked(draft) || !await _confirmsUnsure() || !mounted) return;
    await saveOnce(() => _send(draft));
  }

  Future<void> _send(SessionExercisesDraft draft) async {
    try {
      await saveSessionExercises(ref, sessionId: widget.sessionId, clientId: widget.review.clientId, draft: draft);
      if (!mounted) return;
      _say(_s.confirmed);
      closeSelf();
    } on ApiException catch (_) {
      if (mounted) _say(_s.saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) => staysWhileSaving(UnsavedGuard(
        hasUnsaved: _hasChanges && !isSaving,
        isArabic: _s.isArabic,
        body: _s.unsaved,
        child: _page(),
      ));

  Widget _page() => RtlScaffold(
        isArabic: _s.isArabic,
        appBar: AppBar(title: Text(_s.title)),
        // A Column (not a lazy list) keeps every exercise built, as on the session exercises screen.
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ..._header(),
            for (final row in _form.rows) ..._exercise(row),
            OutlinedButton.icon(
              onPressed: () => setState(() => _form.fromReport.add(ReviewRow.blank())),
              icon: const Icon(Icons.add),
              label: Text(_s.addExercise),
            ),
            if (_form.leftOut.isNotEmpty)
              LeftOutCard(
                parts: _form.leftOut,
                strings: _s,
                onAdd: (part) => _changed(() => _form.addLeftOut(part)),
              ),
          ]),
        ),
        // As wide as the page above it on a tablet, not across the whole iPad.
        bottomNavigationBar: TabletBar(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: FilledButton(
                key: const Key('review_confirm'),
                onPressed: _form.draft.hasEntries && !isSaving ? _confirm : null,
                child: isSaving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_s.confirm),
              ),
            ),
          ),
        ),
      );

  List<Widget> _header() => [
        Text(_form.fromReport.isEmpty ? _s.nothingFound : _s.intro, style: Theme.of(context).textTheme.bodyMedium),
        if (!_hasLibrary) ReviewWarning(_s.noLibrary),
        const SizedBox(height: 12),
        if (_form.saved.isNotEmpty)
          SavedExercisesChoice(
            count: _form.saved.length,
            keep: _form.keepSaved,
            strings: _s,
            onChanged: (keep) => setState(() => _form.keepSaved = keep),
          ),
      ];

  List<Widget> _exercise(ReviewRow row) {
    final notes = ReviewRowNotes(
      row: row,
      isRepeated: _form.isRepeated(row),
      canPick: _hasLibrary,
      strings: _s,
      onPick: (exercise) => _pick(row, exercise),
      onOpenLibrary: () => _openLibrary(row),
    );
    void remove() => _changed(() => _form.remove(row));
    if (!row.isOpen) {
      return [
        ReviewSummaryCard(
          row: row,
          strings: _s,
          notes: notes,
          onEdit: () => setState(() => row.isOpen = true),
          onRemove: remove,
        ),
      ];
    }
    return [
      notes,
      ExerciseRowEditor(
        key: _editorKeys[row.draft] ??= GlobalKey(),
        draft: row.draft,
        isArabic: _s.isArabic,
        suggestions: row.reported != null || !_hasLibrary
            ? null
            : LibraryNameSuggestions(draft: row.draft, isArabic: _s.isArabic, onPick: (exercise) => _pick(row, exercise)),
        showErrors: _showErrors,
        onChanged: _changed,
        onRemove: remove,
      ),
    ];
  }
}
