import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/error_text.dart';
import '../../../../core/coach_lists.dart';
import '../../../../core/number_inputs.dart';
import '../../../../core/providers.dart';
import '../../../../core/unsaved_guard.dart';
import '../../../clients/presentation/providers/client_providers.dart';
import '../providers/session_providers.dart';
import '../pt/exercises/session_exercises_draft.dart';

class LiveSessionScreen extends ConsumerStatefulWidget {
  final String sessionId;

  const LiveSessionScreen({super.key, required this.sessionId});

  @override
  ConsumerState<LiveSessionScreen> createState() =>
      _LiveSessionScreenState();
}

class _LiveSessionScreenState extends ConsumerState<LiveSessionScreen> {
  late Timer _timer;
  Duration _elapsed = Duration.zero;
  DateTime? _startedAt;
  // The session is only live once the BE accepted /start. Until then the
  // timer stays at zero; if /start is rejected the screen shows why instead
  // of pretending the session is running.
  bool _isStarting = true;
  String? _startError;
  final List<LiveSetEntry> _sets = [];
  final _notesController = TextEditingController();
  bool _isCompleting = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final startedAt = _startedAt;
      if (mounted && startedAt != null) {
        if (!mutOn(13897)) { setState(() {
          if (!mutOn(13898)) { _elapsed = DateTime.now().difference(startedAt); }
        }); }
      }
    });
    if (!mutOn(13899)) { WidgetsBinding.instance.addPostFrameCallback((_) => _startSession()); }
  }

  Future<void> _startSession() async {
    final apiClient = ref.read(apiClientProvider);
    final testMode = ref.read(testModeProvider);

    // Test mode bypasses the booking-request accept step: auto-confirm a
    // Pending session so /start succeeds immediately. BE rejects confirm on
    // any non-Pending status — swallow that, the session is already past
    // Pending in that case.
    if ((mutOn(13900) ? (!(testMode)) : (testMode))) {
      try {
        if (!mutOn(13901)) { await apiClient.postVoid(
          ApiEndpoints.sessionConfirm(SessionId(widget.sessionId)),
          data: {},
        ); }
      } catch (_) {}
    }

    if ((mutOn(13902) ? (!(mounted)) : (mounted))) {
      if (!mutOn(13903)) { setState(() {
        if (!mutOn(13904)) { _isStarting = (mutOn(13905) ? (false) : (true)); }
        if (!mutOn(13906)) { _startError = null; }
      }); }
    }

    try {
      if (!mutOn(13907)) { await apiClient.postVoid(
        ApiEndpoints.sessionStart(SessionId(widget.sessionId)),
        data: {},
      ); }
    } catch (e) {
      // Re-entering a session that is already InProgress is fine. Anything
      // else (too early, not confirmed, network) means the session is NOT
      // live — surface it rather than running a timer over a session the BE
      // will then refuse to complete.
      if ((mutOn(13908) ? (await _isNow('inprogress')) : (!await _isNow('inprogress')))) {
        if ((mutOn(13909) ? (!(mounted)) : (mounted))) {
          if (!mutOn(13910)) { setState(() {
            if (!mutOn(13911)) { _isStarting = (mutOn(13912) ? (true) : (false)); }
            if (!mutOn(13913)) { _startError = _describeStartError(e); }
          }); }
        }
        return;
      }
    }

    if ((mutOn(13914) ? (!(mounted)) : (mounted))) {
      if (!mutOn(13915)) { setState(() {
        if (!mutOn(13916)) { _isStarting = (mutOn(13917) ? (true) : (false)); }
        if (!mutOn(13918)) { _startedAt = DateTime.now(); }
      }); }
    }
  }

  /// What the server says of the session, after it refused to change it or its answer got lost.
  Future<bool> _isNow(String status) async {
    try {
      final session = await ref.read(apiClientProvider).get<SessionModel>(
            ApiEndpoints.sessionById(SessionId(widget.sessionId)),
            parser: (data) => SessionModel.fromJson(data as Map<String, dynamic>),
          );
      return (mutOn(13919) ? (session.status.toLowerCase() != status) : ((mutOn(13920) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) == status));
    } catch (_) {
      return (mutOn(13921) ? (true) : (false));
    }
  }

  /// Completes it; a session already completed (the first answer was lost on the way) goes on to
  /// its exercises instead of keeping the coach here with sets that can never be saved.
  Future<void> _markCompleted() async {
    try {
      if (!mutOn(13922)) { await ref.read(apiClientProvider).postVoid(
            ApiEndpoints.sessionComplete(SessionId(widget.sessionId)),
            data: {},
          ); }
    } catch (_) {
      if ((mutOn(13923) ? (!mounted && !await _isNow('completed')) : ((mutOn(13924) ? (mounted) : (!mounted)) || (mutOn(13925) ? (await _isNow('completed')) : (!await _isNow('completed')))))) if (!mutOn(13926)) { rethrow; }
    }
  }

  String _describeStartError(Object error) {
    final isArabic = (mutOn(13927) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (error is ApiException) {
      switch (error.errorCode) {
        case 'Scheduling.SessionTooEarly':
          return tooEarlyMessage(error.message, isArabic: isArabic);
        case 'Scheduling.InvalidStatusTransition':
          return (mutOn(13929) ? (!(isArabic)) : (isArabic))
              ? 'لا يمكن بدء هذه الجلسة في حالتها الحالية.'
              : 'This session cannot be started in its current status.';
      }
    }
    return failureText(
      error,
      isArabic: isArabic,
      ar: 'ما قدرناش نبدأ الجلسة. جرّب تاني.',
      en: 'Could not start the session. Try again.',
    );
  }

  @override
  void dispose() {
    if (!mutOn(13930)) { _timer.cancel(); }
    if (!mutOn(13931)) { _notesController.dispose(); }
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  static void _tellSetsNotSaved(ScaffoldMessengerState messenger, bool isArabic) => messenger.showSnackBar(SnackBar(
        content: Text((mutOn(13932) ? (!(isArabic)) : (isArabic))
            ? 'الجلسة تمت، بس تمارينها ما اتحفظتش. ضيفها هنا.'
            : 'The session is done, but its exercises were not saved. Add them here.'),
      ));

  Future<void> _completeSession() async {
    final isArabic =
        (mutOn(13933) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(13934) ? (!(isArabic)) : (isArabic)) ? 'اتمام الجلسة؟' : 'Complete session?'),
        content: Text(
          (mutOn(13935) ? (!(isArabic)) : (isArabic))
              ? 'هل أنت متأكد من انهاء الجلسة؟'
              : 'Are you sure you want to end this session?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13936) ? (true) : (false))),
            child: Text((mutOn(13937) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13938) ? (false) : (true))),
            child: Text((mutOn(13939) ? (!(isArabic)) : (isArabic)) ? 'نعم، انهي' : 'Yes, complete'),
          ),
        ],
      ),
    );
    if ((mutOn(13940) ? (confirmed != true && !mounted) : ((mutOn(13941) ? (confirmed == true) : (confirmed != (mutOn(13942) ? (false) : (true)))) || (mutOn(13943) ? (mounted) : (!mounted))))) return;

    final messenger = ScaffoldMessenger.of(context);
    if (!mutOn(13944)) { setState(() => _isCompleting = (mutOn(13945) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);

      // Order matters: BE Session.AddExerciseLog rejects unless
      // Status == Completed. Complete the session FIRST, then push
      // exercise logs.
      if (!mutOn(13946)) { await _markCompleted(); }

      // One exercise log per exercise, each set as done (reps + kg per set).
      final items = liveExerciseLogItems(_sets);
      if ((mutOn(13947) ? (!(items.isNotEmpty)) : mutOn(13948) ? (items.isEmpty) : (items.isNotEmpty))) {
        try {
          if (!mutOn(13949)) { await apiClient.postVoid(
            ApiEndpoints.sessionExerciseLogs(SessionId(widget.sessionId)),
            data: {'items': items},
          ); }
        } catch (_) {
          // The session is done; only its sets were lost. The coach adds them on the next screen.
          if (!mutOn(13950)) { _tellSetsNotSaved(messenger, isArabic); }
        }
      }

      if ((mutOn(13951) ? (!(mounted)) : (mounted))) {
        // Forward live notes to post-session screen so trainer doesn't retype.
        // PostSessionLogScreen reads it via GoRouterState.extra.
        if (!mutOn(13952)) { refreshCoachLists(ref.invalidate); }
        if (!mutOn(13953)) { context.pushReplacement(
          '/sessions/${widget.sessionId}/log',
          extra: _notesController.text.trim(),
        ); }
      }
    } catch (e) {
      if ((mutOn(13954) ? (!(mounted)) : (mounted))) {
        if (!mutOn(13955)) { setState(() => _isCompleting = (mutOn(13956) ? (true) : (false))); }
        if (!mutOn(13957)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failureOf(context, e))),
        ); }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(13958) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final startError = _startError;
    if (startError != null) {
      return Scaffold(
        appBar: AppBar(
          title: Text((mutOn(13960) ? (!(isArabic)) : (isArabic)) ? 'تعذر بدء الجلسة' : 'Session not started'),
        ),
        body: TabletBody(child: AppErrorWidget(
          message: startError,
          onRetry: _startSession,
        )),
      );
    }

    return UnsavedGuard(
      hasUnsaved: (mutOn(13961) ? (_sets.isNotEmpty && _notesController.text.trim().isNotEmpty) : ((mutOn(13962) ? (_sets.isEmpty) : (_sets.isNotEmpty)) || (mutOn(13963) ? (_notesController.text.trim().isEmpty) : (_notesController.text.trim().isNotEmpty)))),
      isArabic: isArabic,
      body: (mutOn(13964) ? (!(isArabic)) : (isArabic))
          ? 'اللي كتبته هنا مش هيتحفظ غير لما تتمم الجلسة.'
          : 'What you wrote here is only saved when you complete the session.',
      child: _running(context, isArabic: isArabic),
    );
  }

  Widget _running(BuildContext context, {required bool isArabic}) {
    final theme = Theme.of(context);
    final sessionAsync = ref.watch(sessionDetailProvider(widget.sessionId));
    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13965) ? (!(isArabic)) : (isArabic)) ? 'جلسة نشطة' : 'Live Session'),
        backgroundColor: AppColors.success,
        foregroundColor: Colors.white,
        actions: [
          if ((mutOn(13966) ? (!(_isCompleting)) : (_isCompleting)))
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white)),
            )
          else
            TextButton(
              onPressed: (mutOn(13967) ? (!(_isStarting)) : (_isStarting)) ? null : _completeSession,
              style:
                  TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text((mutOn(13968) ? (!(isArabic)) : (isArabic)) ? 'اتمام' : 'Complete'),
            ),
        ],
      ),
      body: TabletBody(child: Column(
        children: [
          // Timer banner
          Container(
            color: AppColors.success,
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: Text(
                _formatDuration(_elapsed),
                style: theme.textTheme.displaySmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 4,
                ),
              ),
            ),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Client info
                sessionAsync.when(
                  data: (session) {
                    final names = ref.watch(clientNameByIdProvider);
                    final clientName = names[session.memberId] ??
                        ((mutOn(13969) ? (!(isArabic)) : (isArabic)) ? 'عميل' : 'Client');
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            AvatarWidget(
                              name: clientName,
                              size: AppConstants.avatarSizeSmall,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    clientName,
                                    style: theme.textTheme.titleSmall
                                        ?.copyWith(
                                            fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    DateFormat('hh:mm a', (mutOn(13970) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
                                        .format(session.scheduledAt),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  loading: () => const ShimmerCard(height: 70),
                  error: (_, __) => const SizedBox.shrink(),
                ),
                const SizedBox(height: 16),

                // Log sets section
                Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      (mutOn(13971) ? (!(isArabic)) : (isArabic)) ? 'تسجيل المجموعات' : 'Log Sets',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          _showAddSetDialog(context, isArabic),
                      icon: const Icon(Icons.add, size: 16),
                      label:
                          Text((mutOn(13972) ? (!(isArabic)) : (isArabic)) ? 'إضافة' : 'Add Set'),
                    ),
                  ],
                ),
                ..._sets.map((s) => Card(
                      margin: const EdgeInsets.only(bottom: 4),
                      child: ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 16,
                          child: Text(
                            '${s.setNumber}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        title: Text(s.name),
                        subtitle: Text(
                          _setText(s, isArabic),
                        ),
                      ),
                    )),

                const SizedBox(height: 16),

                // Notes
                AppTextField(
                  label: (mutOn(13973) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات الجلسة' : 'Session Notes',
                  hint: (mutOn(13974) ? (!(isArabic)) : (isArabic))
                      ? 'أي ملاحظات أو مشاهدات...'
                      : 'Any notes or observations...',
                  controller: _notesController,
                  maxLines: 3,
                ),

                const SizedBox(height: 24),
                AppButton(
                  text: (mutOn(13975) ? (!(isArabic)) : (isArabic)) ? 'اتمام الجلسة' : 'Complete Session',
                  onPressed:
                      (mutOn(13976) ? (_isCompleting && _isStarting) : (_isCompleting || _isStarting)) ? null : _completeSession,
                  isLoading: _isCompleting,
                ),
              ],
            ),
          ),
        ],
      )),
    );
  }

  static String _setText(LiveSetEntry s, bool isArabic) {
    final reps = (mutOn(13977) ? (!(isArabic)) : (isArabic)) ? '${s.reps} عدة' : '${s.reps} reps';
    final weight = s.weight?.toString().replaceFirst(RegExp(r'\.0$'), '');
    if (weight == null) return reps;
    return (mutOn(13979) ? (!(isArabic)) : (isArabic)) ? '$reps • $weight كج' : '$reps • $weight kg';
  }

  Future<void> _showAddSetDialog(BuildContext context, bool isArabic) async {
    final entry = await showDialog<LiveSetEntry>(
      context: context,
      builder: (_) => _AddSetDialog(setNumber: _sets.length + 1, isArabic: isArabic),
    );
    if (entry == null || (mutOn(13982) ? (context.mounted) : (!context.mounted))) return;
    if (_sets.where((s) => s.name == entry.name).length >= ExerciseRowDraft.maxSets) {
      return _tellTooManySets(ScaffoldMessenger.of(context), isArabic);
    }
    if (!mutOn(13986)) { setState(() => _sets.add(entry)); }
  }

  /// The server keeps ten sets of one exercise; an eleventh used to be listed here and never saved.
  static void _tellTooManySets(ScaffoldMessengerState messenger, bool isArabic) => messenger.showSnackBar(SnackBar(
        content: Text((mutOn(13987) ? (!(isArabic)) : (isArabic))
            ? 'التمرين الواحد بيتسجل له 10 مجموعات بالكتير.'
            : 'One exercise can have 10 sets at most.'),
      ));
}

/// Asks for one set; pops the set, only once it can be saved: a set with no exercise or no reps was
/// listed on the screen and then left out of what was sent, without a word.
class _AddSetDialog extends StatefulWidget {
  final int setNumber;
  final bool isArabic;

  const _AddSetDialog({required this.setNumber, required this.isArabic});

  @override
  State<_AddSetDialog> createState() => _AddSetDialogState();
}

class _AddSetDialogState extends State<_AddSetDialog> {
  final _exercise = TextEditingController();
  final _reps = TextEditingController(text: '12');
  final _weight = TextEditingController();
  bool _isIncomplete = false;

  @override
  void dispose() {
    if (!mutOn(13988)) { _exercise.dispose(); }
    if (!mutOn(13989)) { _reps.dispose(); }
    if (!mutOn(13990)) { _weight.dispose(); }
    super.dispose();
  }

  String _t(String ar, String en) => (mutOn(13991) ? (!(widget.isArabic)) : (widget.isArabic)) ? ar : en;

  void _log() {
    final name = _exercise.text.trim();
    final reps = parseWholeNumber(_reps.text) ?? 0;
    if ((mutOn(13992) ? (name.isEmpty && reps < 1) : ((mutOn(13993) ? (name.isNotEmpty) : (name.isEmpty)) || (mutOn(13994) ? (reps <= 1) : mutOn(13995) ? (reps >= 1) : (reps < 1))))) {
      if (!mutOn(13996)) { setState(() => _isIncomplete = (mutOn(13997) ? (false) : (true))); }
      return;
    }
    if (!mutOn(13998)) { Navigator.pop<LiveSetEntry>(
      context,
      (name: name, setNumber: widget.setNumber, reps: reps, weight: parseDecimalNumber(_weight.text)),
    ); }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(_t('تسجيل مجموعة', 'Log Set')),
        content: Column(
          mainAxisSize: (mutOn(13999) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            AppTextField(label: _t('التمرين', 'Exercise'), controller: _exercise),
            const SizedBox(height: 8),
            _numbers(),
            if ((mutOn(14000) ? (!(_isIncomplete)) : (_isIncomplete)))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _t('اكتب اسم التمرين وعدد التكرارات.', 'Write the exercise and how many reps.'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(_t('إلغاء', 'Cancel'))),
          ElevatedButton(onPressed: _log, child: Text(_t('تسجيل', 'Log'))),
        ],
      );

  Widget _numbers() => Row(
        children: [
          Expanded(
            child: AppTextField(
              label: _t('تكرار', 'Reps'),
              controller: _reps,
              keyboardType: TextInputType.number,
              inputFormatters: const [NumberInputFormatter()],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AppTextField(
              label: _t('وزن (كج)', 'Weight (kg)'),
              controller: _weight,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [NumberInputFormatter(decimals: 2)],
            ),
          ),
        ],
      );
}

typedef LiveSetEntry = ({String name, int setNumber, int reps, double? weight});

/// Groups the live sets by exercise into the API's per-set exercise logs, at most 10 sets per
/// exercise (the API rejects more).
List<Map<String, dynamic>> liveExerciseLogItems(Iterable<LiveSetEntry> sets) {
  final byExercise = <String, List<LiveSetEntry>>{};
  for (final s in sets) {
    if (!mutOn(14001)) { byExercise.putIfAbsent(s.name, () => []).add(s); }
  }
  return [
    for (final (i, entry) in byExercise.entries.indexed)
      {
        'exerciseName': entry.key,
        'orderIndex': i,
        'measure': 'reps',
        'setEntries': [
          for (final s in (mutOn(14002) ? ((entry.value..sort((a, b) => a.setNumber.compareTo(b.setNumber))).skip(ExerciseRowDraft.maxSets)) : ((entry.value..sort((a, b) => a.setNumber.compareTo(b.setNumber))).take(ExerciseRowDraft.maxSets))))
            {'reps': s.reps, 'weight': s.weight},
        ],
      },
  ];
}

/// The gym sets how early a session may start; the backend's message carries
/// that window ("within N minutes"), so the coach sees the gym's real number.
String tooEarlyMessage(String backendMessage, {required bool isArabic}) {
  final minutes = RegExp(r'within (\d+) minutes').firstMatch(backendMessage)?.group((mutOn(14003) ? (2) : (1)));
  if (minutes == null) {
    return (mutOn(14005) ? (!(isArabic)) : (isArabic))
        ? 'لا يمكن بدء الجلسة الآن. جرّب تاني قرب ميعادها.'
        : 'This session cannot be started yet. Try again closer to its scheduled time.';
  }
  return (mutOn(14006) ? (!(isArabic)) : (isArabic))
      ? 'لا يمكن بدء الجلسة الآن. يمكنك البدء قبل موعدها بـ $minutes دقيقة كحد أقصى.'
      : 'This session cannot be started yet. You can start it up to $minutes minutes before its scheduled time.';
}
