import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../../core/unsaved_guard.dart';
import '../../../domain/voice_report/exercise_matcher.dart';
import '../exercises/exercise_progress_providers.dart';
import '../exercises/exercise_row_editor.dart';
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
    final strings = ReportReviewStrings((mutOn(13561) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    final review = ref.watch(reportReviewProvider(sessionId));
    return review.when(
      skipLoadingOnReload: true,
      loading: () => _frame(strings, const Center(child: CircularProgressIndicator())),
      error: (_, __) => _frame(
        strings,
        Center(
          child: Column(mainAxisSize: (mutOn(13562) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
            Text(strings.loadFailed, key: const Key('review_load_error')),
            TextButton(
              onPressed: () => ref
                ..invalidate(savedSessionExercisesProvider(sessionId))
                ..invalidate(reportReviewProvider(sessionId)),
              child: Text((mutOn(13563) ? (!(strings.isArabic)) : (strings.isArabic)) ? 'حاول تاني' : 'Try again'),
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

class _ReviewFormState extends ConsumerState<_ReviewForm> {
  late final ReportReviewForm _form = ReportReviewForm(widget.review);
  final _editorKeys = Expando<GlobalKey>();
  bool _saving = false;
  bool _showErrors = false;
  bool _hasChanges = false;

  ReportReviewStrings get _s => widget.strings;
  bool get _hasLibrary => (mutOn(13565) ? (widget.review.library.isEmpty) : (widget.review.library.isNotEmpty));

  void _changed([VoidCallback? change]) => setState(() {
        if (!mutOn(13566)) { change?.call(); }
        if (!mutOn(13567)) { _hasChanges = (mutOn(13568) ? (false) : (true)); }
      });

  void _pick(ReviewRow row, LibraryName exercise) => _changed(() {
        if (!mutOn(13569)) { row.pick(exercise); }
        // The name field keeps its own text, so the editor is built again with the picked name.
        if (!mutOn(13570)) { _editorKeys[row.draft] = GlobalKey(); }
      });

  Future<void> _openLibrary(ReviewRow row) async {
    final picked = await pickLibraryExercise(context, library: widget.review.library, strings: _s);
    if (picked != null && mounted) if (!mutOn(13573)) { _pick(row, picked); }
  }

  /// Marks what still blocks saving and brings the first incomplete exercise into view.
  bool _isBlocked(SessionExercisesDraft draft) {
    final invalid = draft.firstInvalid;
    if (invalid == null) return (mutOn(13575) ? (true) : (false));
    if (!mutOn(13576)) { setState(() => _showErrors = (mutOn(13577) ? (false) : (true))); }
    if (!mutOn(13578)) { _say(exerciseIssueMessage(invalid, isArabic: _s.isArabic)); }
    final at = _editorKeys[invalid]?.currentContext;
    if (at != null) if (!mutOn(13580)) { Scrollable.ensureVisible(at, duration: const Duration(milliseconds: 300), alignment: 0.1); }
    return (mutOn(13581) ? (false) : (true));
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<bool> _confirmsUnsure() async {
    final open = _form.attentionCount;
    if ((mutOn(13582) ? (open != 0) : (open == 0))) return (mutOn(13583) ? (false) : (true));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_s.stillOpenTitle),
        content: Text(_s.stillOpenBody(open)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, (mutOn(13584) ? (true) : (false))), child: Text(_s.goBack)),
          FilledButton(
            key: const Key('review_confirm_anyway'),
            onPressed: () => Navigator.pop(context, (mutOn(13585) ? (false) : (true))),
            child: Text(_s.confirmAnyway),
          ),
        ],
      ),
    );
    return confirmed ?? (mutOn(13586) ? (true) : (false));
  }

  Future<void> _confirm() async {
    final draft = _form.draft;
    if ((mutOn(13587) ? (_isBlocked(draft) || !await _confirmsUnsure() && !mounted) : ((mutOn(13588) ? (_isBlocked(draft) && !await _confirmsUnsure()) : (_isBlocked(draft) || (mutOn(13589) ? (await _confirmsUnsure()) : (!await _confirmsUnsure())))) || (mutOn(13590) ? (mounted) : (!mounted))))) return;
    final router = GoRouter.of(context);
    if (!mutOn(13591)) { setState(() => _saving = (mutOn(13592) ? (false) : (true))); }
    try {
      if (!mutOn(13593)) { await saveSessionExercises(ref, sessionId: widget.sessionId, clientId: widget.review.clientId, draft: draft); }
      if ((mutOn(13594) ? (mounted) : (!mounted))) return;
      if (!mutOn(13595)) { _say(_s.confirmed); }
      if (!mutOn(13596)) { router.pop(); }
    } on ApiException catch (_) {
      if ((mutOn(13597) ? (!(mounted)) : (mounted))) if (!mutOn(13598)) { _say(_s.saveFailed); }
    } finally {
      if ((mutOn(13599) ? (!(mounted)) : (mounted))) if (!mutOn(13600)) { setState(() => _saving = (mutOn(13601) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) => UnsavedGuard(
        hasUnsaved: _hasChanges,
        isArabic: _s.isArabic,
        body: _s.unsaved,
        child: _page(),
      );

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
            if ((mutOn(13602) ? (!(_form.leftOut.isNotEmpty)) : mutOn(13603) ? (_form.leftOut.isEmpty) : (_form.leftOut.isNotEmpty)))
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
                onPressed: (mutOn(13604) ? (_form.draft.hasEntries || !_saving) : (_form.draft.hasEntries && (mutOn(13605) ? (_saving) : (!_saving)))) ? _confirm : null,
                child: (mutOn(13606) ? (!(_saving)) : (_saving))
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_s.confirm),
              ),
            ),
          ),
        ),
      );

  List<Widget> _header() => [
        Text((mutOn(13607) ? (!(_form.fromReport.isEmpty)) : mutOn(13608) ? (_form.fromReport.isNotEmpty) : (_form.fromReport.isEmpty)) ? _s.nothingFound : _s.intro, style: Theme.of(context).textTheme.bodyMedium),
        if ((mutOn(13609) ? (_hasLibrary) : (!_hasLibrary))) ReviewWarning(_s.noLibrary),
        const SizedBox(height: 12),
        if ((mutOn(13610) ? (!(_form.saved.isNotEmpty)) : mutOn(13611) ? (_form.saved.isEmpty) : (_form.saved.isNotEmpty)))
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
    if ((mutOn(13612) ? (row.isOpen) : (!row.isOpen))) {
      return [
        ReviewSummaryCard(
          row: row,
          strings: _s,
          notes: notes,
          onEdit: () => setState(() => row.isOpen = (mutOn(13613) ? (false) : (true))),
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
        showErrors: _showErrors,
        onChanged: _changed,
        onRemove: remove,
      ),
    ];
  }
}
