import 'dart:async';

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
        setState(() {
          _elapsed = DateTime.now().difference(startedAt);
        });
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _startSession());
  }

  Future<void> _startSession() async {
    final apiClient = ref.read(apiClientProvider);
    final testMode = ref.read(testModeProvider);

    // Test mode bypasses the booking-request accept step: auto-confirm a
    // Pending session so /start succeeds immediately. BE rejects confirm on
    // any non-Pending status — swallow that, the session is already past
    // Pending in that case.
    if (testMode) {
      try {
        await apiClient.postVoid(
          ApiEndpoints.sessionConfirm(SessionId(widget.sessionId)),
          data: {},
        );
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _isStarting = true;
        _startError = null;
      });
    }

    try {
      await apiClient.postVoid(
        ApiEndpoints.sessionStart(SessionId(widget.sessionId)),
        data: {},
      );
    } catch (e) {
      // Re-entering a session that is already InProgress is fine. Anything
      // else (too early, not confirmed, network) means the session is NOT
      // live — surface it rather than running a timer over a session the BE
      // will then refuse to complete.
      if (!await _isNow('inprogress')) {
        if (mounted) {
          setState(() {
            _isStarting = false;
            _startError = _describeStartError(e);
          });
        }
        return;
      }
    }

    if (mounted) {
      setState(() {
        _isStarting = false;
        _startedAt = DateTime.now();
      });
    }
  }

  /// What the server says of the session, after it refused to change it or its answer got lost.
  Future<bool> _isNow(String status) async {
    try {
      final session = await ref.read(apiClientProvider).get<SessionModel>(
            ApiEndpoints.sessionById(SessionId(widget.sessionId)),
            parser: (data) => SessionModel.fromJson(data as Map<String, dynamic>),
          );
      return session.status.toLowerCase() == status;
    } catch (_) {
      return false;
    }
  }

  /// Completes it; a session already completed (the first answer was lost on the way) goes on to
  /// its exercises instead of keeping the coach here with sets that can never be saved.
  Future<void> _markCompleted() async {
    try {
      await ref.read(apiClientProvider).postVoid(
            ApiEndpoints.sessionComplete(SessionId(widget.sessionId)),
            data: {},
          );
    } catch (_) {
      if (!mounted || !await _isNow('completed')) rethrow;
    }
  }

  String _describeStartError(Object error) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    if (error is ApiException) {
      switch (error.errorCode) {
        case 'Scheduling.SessionTooEarly':
          return tooEarlyMessage(error.message, isArabic: isArabic);
        case 'Scheduling.InvalidStatusTransition':
          return isArabic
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
    _timer.cancel();
    _notesController.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  static void _tellSetsNotSaved(ScaffoldMessengerState messenger, bool isArabic) => messenger.showSnackBar(SnackBar(
        content: Text(isArabic
            ? 'الجلسة تمت، بس تمارينها ما اتحفظتش. ضيفها هنا.'
            : 'The session is done, but its exercises were not saved. Add them here.'),
      ));

  Future<void> _completeSession() async {
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isArabic ? 'اتمام الجلسة؟' : 'Complete session?'),
        content: Text(
          isArabic
              ? 'هل أنت متأكد من انهاء الجلسة؟'
              : 'Are you sure you want to end this session?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isArabic ? 'نعم، انهي' : 'Yes, complete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isCompleting = true);
    try {
      final apiClient = ref.read(apiClientProvider);

      // Order matters: BE Session.AddExerciseLog rejects unless
      // Status == Completed. Complete the session FIRST, then push
      // exercise logs.
      await _markCompleted();

      // One exercise log per exercise, each set as done (reps + kg per set).
      final items = liveExerciseLogItems(_sets);
      if (items.isNotEmpty) {
        try {
          await apiClient.postVoid(
            ApiEndpoints.sessionExerciseLogs(SessionId(widget.sessionId)),
            data: {'items': items},
          );
        } catch (_) {
          // The session is done; only its sets were lost. The coach adds them on the next screen.
          _tellSetsNotSaved(messenger, isArabic);
        }
      }

      if (mounted) {
        // Forward live notes to post-session screen so trainer doesn't retype.
        // PostSessionLogScreen reads it via GoRouterState.extra.
        refreshCoachLists(ref.invalidate);
        context.pushReplacement(
          '/sessions/${widget.sessionId}/log',
          extra: _notesController.text.trim(),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isCompleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failureOf(context, e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final startError = _startError;
    if (startError != null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(isArabic ? 'تعذر بدء الجلسة' : 'Session not started'),
        ),
        body: TabletBody(child: AppErrorWidget(
          message: startError,
          onRetry: _startSession,
        )),
      );
    }

    return UnsavedGuard(
      hasUnsaved: _sets.isNotEmpty || _notesController.text.trim().isNotEmpty,
      isArabic: isArabic,
      body: isArabic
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
        title: Text(isArabic ? 'جلسة نشطة' : 'Live Session'),
        backgroundColor: AppColors.success,
        foregroundColor: Colors.white,
        actions: [
          if (_isCompleting)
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
              onPressed: _isStarting ? null : _completeSession,
              style:
                  TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text(isArabic ? 'اتمام' : 'Complete'),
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
                        (isArabic ? 'عميل' : 'Client');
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
                                    DateFormat('hh:mm a', isArabic ? 'ar' : 'en')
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
                      isArabic ? 'تسجيل المجموعات' : 'Log Sets',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          _showAddSetDialog(context, isArabic),
                      icon: const Icon(Icons.add, size: 16),
                      label:
                          Text(isArabic ? 'إضافة' : 'Add Set'),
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
                  label: isArabic ? 'ملاحظات الجلسة' : 'Session Notes',
                  hint: isArabic
                      ? 'أي ملاحظات أو مشاهدات...'
                      : 'Any notes or observations...',
                  controller: _notesController,
                  maxLines: 3,
                ),

                const SizedBox(height: 24),
                AppButton(
                  text: isArabic ? 'اتمام الجلسة' : 'Complete Session',
                  onPressed:
                      _isCompleting || _isStarting ? null : _completeSession,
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
    final reps = isArabic ? '${s.reps} ${ArabicNoun.reps.beside(s.reps)}' : '${s.reps} reps';
    final weight = s.weight?.toString().replaceFirst(RegExp(r'\.0$'), '');
    if (weight == null) return reps;
    return isArabic ? '$reps • $weight كج' : '$reps • $weight kg';
  }

  Future<void> _showAddSetDialog(BuildContext context, bool isArabic) async {
    final entry = await showDialog<LiveSetEntry>(
      context: context,
      builder: (_) => _AddSetDialog(setNumber: _sets.length + 1, isArabic: isArabic),
    );
    if (entry == null || !context.mounted) return;
    if (_sets.where((s) => s.name == entry.name).length >= ExerciseRowDraft.maxSets) {
      return _tellTooManySets(ScaffoldMessenger.of(context), isArabic);
    }
    setState(() => _sets.add(entry));
  }

  /// The server keeps ten sets of one exercise; an eleventh used to be listed here and never saved.
  static void _tellTooManySets(ScaffoldMessengerState messenger, bool isArabic) => messenger.showSnackBar(SnackBar(
        content: Text(isArabic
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
    _exercise.dispose();
    _reps.dispose();
    _weight.dispose();
    super.dispose();
  }

  String _t(String ar, String en) => widget.isArabic ? ar : en;

  void _log() {
    final name = _exercise.text.trim();
    final reps = parseWholeNumber(_reps.text) ?? 0;
    if (name.isEmpty || reps < 1) {
      setState(() => _isIncomplete = true);
      return;
    }
    Navigator.pop<LiveSetEntry>(
      context,
      (name: name, setNumber: widget.setNumber, reps: reps, weight: parseDecimalNumber(_weight.text)),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(_t('تسجيل مجموعة', 'Log Set')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(label: _t('التمرين', 'Exercise'), controller: _exercise),
            const SizedBox(height: 8),
            _numbers(),
            if (_isIncomplete)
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
    byExercise.putIfAbsent(s.name, () => []).add(s);
  }
  return [
    for (final (i, entry) in byExercise.entries.indexed)
      {
        'exerciseName': entry.key,
        'orderIndex': i,
        'measure': 'reps',
        'setEntries': [
          for (final s in (entry.value..sort((a, b) => a.setNumber.compareTo(b.setNumber))).take(ExerciseRowDraft.maxSets))
            {'reps': s.reps, 'weight': s.weight},
        ],
      },
  ];
}

/// The gym sets how early a session may start; the backend's message carries
/// that window ("within N minutes"), so the coach sees the gym's real number.
String tooEarlyMessage(String backendMessage, {required bool isArabic}) {
  final minutes = RegExp(r'within (\d+) minutes').firstMatch(backendMessage)?.group(1);
  if (minutes == null) {
    return isArabic
        ? 'لا يمكن بدء الجلسة الآن. جرّب تاني قرب ميعادها.'
        : 'This session cannot be started yet. Try again closer to its scheduled time.';
  }
  return isArabic
      ? 'لا يمكن بدء الجلسة الآن. يمكنك البدء قبل موعدها بـ $minutes دقيقة كحد أقصى.'
      : 'This session cannot be started yet. You can start it up to $minutes minutes before its scheduled time.';
}
