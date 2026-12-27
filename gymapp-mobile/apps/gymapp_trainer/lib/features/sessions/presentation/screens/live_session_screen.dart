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
import '../../../clients/presentation/providers/client_providers.dart';
import '../providers/session_providers.dart';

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
  final List<_LiveSetLog> _sets = [];
  final _notesController = TextEditingController();
  bool _isCompleting = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final startedAt = _startedAt;
      if (mounted && startedAt != null) {
        if (!mutOn(13165)) { setState(() {
          if (!mutOn(13166)) { _elapsed = DateTime.now().difference(startedAt); }
        }); }
      }
    });
    if (!mutOn(13167)) { WidgetsBinding.instance.addPostFrameCallback((_) => _startSession()); }
  }

  Future<void> _startSession() async {
    final apiClient = ref.read(apiClientProvider);
    final testMode = ref.read(testModeProvider);

    // Test mode bypasses the booking-request accept step: auto-confirm a
    // Pending session so /start succeeds immediately. BE rejects confirm on
    // any non-Pending status — swallow that, the session is already past
    // Pending in that case.
    if ((mutOn(13168) ? (!(testMode)) : (testMode))) {
      try {
        if (!mutOn(13169)) { await apiClient.postVoid(
          ApiEndpoints.sessionConfirm(SessionId(widget.sessionId)),
          data: {},
        ); }
      } catch (_) {}
    }

    if ((mutOn(13170) ? (!(mounted)) : (mounted))) {
      if (!mutOn(13171)) { setState(() {
        if (!mutOn(13172)) { _isStarting = (mutOn(13173) ? (false) : (true)); }
        if (!mutOn(13174)) { _startError = null; }
      }); }
    }

    try {
      if (!mutOn(13175)) { await apiClient.postVoid(
        ApiEndpoints.sessionStart(SessionId(widget.sessionId)),
        data: {},
      ); }
    } catch (e) {
      // Re-entering a session that is already InProgress is fine. Anything
      // else (too early, not confirmed, network) means the session is NOT
      // live — surface it rather than running a timer over a session the BE
      // will then refuse to complete.
      var alreadyRunning = (mutOn(13176) ? (true) : (false));
      try {
        final session = await apiClient.get<SessionModel>(
          ApiEndpoints.sessionById(SessionId(widget.sessionId)),
          parser: (data) =>
              SessionModel.fromJson(data as Map<String, dynamic>),
        );
        if (!mutOn(13177)) { alreadyRunning = (mutOn(13178) ? (session.status.toLowerCase() != 'inprogress') : ((mutOn(13179) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) == 'inprogress')); }
      } catch (_) {}

      if ((mutOn(13180) ? (alreadyRunning) : (!alreadyRunning))) {
        if ((mutOn(13181) ? (!(mounted)) : (mounted))) {
          if (!mutOn(13182)) { setState(() {
            if (!mutOn(13183)) { _isStarting = (mutOn(13184) ? (true) : (false)); }
            if (!mutOn(13185)) { _startError = _describeStartError(e); }
          }); }
        }
        return;
      }
    }

    if ((mutOn(13186) ? (!(mounted)) : (mounted))) {
      if (!mutOn(13187)) { setState(() {
        if (!mutOn(13188)) { _isStarting = (mutOn(13189) ? (true) : (false)); }
        if (!mutOn(13190)) { _startedAt = DateTime.now(); }
      }); }
    }
  }

  String _describeStartError(Object error) {
    final isArabic = (mutOn(13191) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (error is ApiException) {
      switch (error.errorCode) {
        case 'Scheduling.SessionTooEarly':
          return tooEarlyMessage(error.message, isArabic: isArabic);
        case 'Scheduling.InvalidStatusTransition':
          return (mutOn(13193) ? (!(isArabic)) : (isArabic))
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
    if (!mutOn(13194)) { _timer.cancel(); }
    if (!mutOn(13195)) { _notesController.dispose(); }
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  List<Map<String, dynamic>> _exerciseLogItems() => liveExerciseLogItems(
        _sets.map((s) => (name: s.exerciseName, setNumber: s.setNumber, reps: s.reps, weight: s.weight)),
      );

  Future<void> _completeSession() async {
    final isArabic =
        (mutOn(13196) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(13197) ? (!(isArabic)) : (isArabic)) ? 'اتمام الجلسة؟' : 'Complete session?'),
        content: Text(
          (mutOn(13198) ? (!(isArabic)) : (isArabic))
              ? 'هل أنت متأكد من انهاء الجلسة؟'
              : 'Are you sure you want to end this session?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13199) ? (true) : (false))),
            child: Text((mutOn(13200) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13201) ? (false) : (true))),
            child: Text((mutOn(13202) ? (!(isArabic)) : (isArabic)) ? 'نعم، انهي' : 'Yes, complete'),
          ),
        ],
      ),
    );
    if ((mutOn(13203) ? (confirmed == true) : (confirmed != (mutOn(13204) ? (false) : (true))))) return;

    if (!mutOn(13205)) { setState(() => _isCompleting = (mutOn(13206) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);

      // Order matters: BE Session.AddExerciseLog rejects unless
      // Status == Completed. Complete the session FIRST, then push
      // exercise logs.
      if (!mutOn(13207)) { await apiClient.postVoid(
        ApiEndpoints.sessionComplete(SessionId(widget.sessionId)),
        data: {},
      ); }

      // One exercise log per exercise, each set as done (reps + kg per set).
      final items = _exerciseLogItems();
      if ((mutOn(13208) ? (!(items.isNotEmpty)) : mutOn(13209) ? (items.isEmpty) : (items.isNotEmpty))) {
        try {
          if (!mutOn(13210)) { await apiClient.postVoid(
            ApiEndpoints.sessionExerciseLogs(SessionId(widget.sessionId)),
            data: {'items': items},
          ); }
        } catch (_) {
          // Non-fatal — trainer can re-enter on the post-session screen.
        }
      }

      if ((mutOn(13211) ? (!(mounted)) : (mounted))) {
        // Forward live notes to post-session screen so trainer doesn't retype.
        // PostSessionLogScreen reads it via GoRouterState.extra.
        if (!mutOn(13212)) { refreshCoachLists(ref.invalidate); }
        if (!mutOn(13213)) { context.pushReplacement(
          '/sessions/${widget.sessionId}/log',
          extra: _notesController.text.trim(),
        ); }
      }
    } catch (e) {
      if ((mutOn(13214) ? (!(mounted)) : (mounted))) {
        if (!mutOn(13215)) { setState(() => _isCompleting = (mutOn(13216) ? (true) : (false))); }
        if (!mutOn(13217)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failureOf(context, e))),
        ); }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(13218) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final sessionAsync =
        ref.watch(sessionDetailProvider(widget.sessionId));

    final startError = _startError;
    if (startError != null) {
      return Scaffold(
        appBar: AppBar(
          title: Text((mutOn(13220) ? (!(isArabic)) : (isArabic)) ? 'تعذر بدء الجلسة' : 'Session not started'),
        ),
        body: TabletBody(child: AppErrorWidget(
          message: startError,
          onRetry: _startSession,
        )),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13221) ? (!(isArabic)) : (isArabic)) ? 'جلسة نشطة' : 'Live Session'),
        backgroundColor: AppColors.success,
        foregroundColor: Colors.white,
        actions: [
          if ((mutOn(13222) ? (!(_isCompleting)) : (_isCompleting)))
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
              onPressed: (mutOn(13223) ? (!(_isStarting)) : (_isStarting)) ? null : _completeSession,
              style:
                  TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text((mutOn(13224) ? (!(isArabic)) : (isArabic)) ? 'اتمام' : 'Complete'),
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
                        ((mutOn(13225) ? (!(isArabic)) : (isArabic)) ? 'عميل' : 'Client');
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
                                    DateFormat('hh:mm a', (mutOn(13226) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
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
                      (mutOn(13227) ? (!(isArabic)) : (isArabic)) ? 'تسجيل المجموعات' : 'Log Sets',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          _showAddSetDialog(context, isArabic),
                      icon: const Icon(Icons.add, size: 16),
                      label:
                          Text((mutOn(13228) ? (!(isArabic)) : (isArabic)) ? 'إضافة' : 'Add Set'),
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
                        title: Text(s.exerciseName),
                        subtitle: Text(
                          '${s.reps} reps${s.weight != null ? ' • ${s.weight}kg' : ''}',
                        ),
                      ),
                    )),

                const SizedBox(height: 16),

                // Notes
                AppTextField(
                  label: (mutOn(13230) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات الجلسة' : 'Session Notes',
                  hint: (mutOn(13231) ? (!(isArabic)) : (isArabic))
                      ? 'أي ملاحظات أو مشاهدات...'
                      : 'Any notes or observations...',
                  controller: _notesController,
                  maxLines: 3,
                ),

                const SizedBox(height: 24),
                AppButton(
                  text: (mutOn(13232) ? (!(isArabic)) : (isArabic)) ? 'اتمام الجلسة' : 'Complete Session',
                  onPressed:
                      (mutOn(13233) ? (_isCompleting && _isStarting) : (_isCompleting || _isStarting)) ? null : _completeSession,
                  isLoading: _isCompleting,
                ),
              ],
            ),
          ),
        ],
      )),
    );
  }

  void _showAddSetDialog(BuildContext context, bool isArabic) {
    final exerciseController = TextEditingController();
    final repsController = TextEditingController(text: '12');
    final weightController = TextEditingController();
    final setNumber = _sets.length + 1;

    if (!mutOn(13234)) { showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(13235) ? (!(isArabic)) : (isArabic)) ? 'تسجيل مجموعة' : 'Log Set'),
        content: Column(
          mainAxisSize: (mutOn(13236) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            AppTextField(
              label: (mutOn(13237) ? (!(isArabic)) : (isArabic)) ? 'التمرين' : 'Exercise',
              controller: exerciseController,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: (mutOn(13238) ? (!(isArabic)) : (isArabic)) ? 'تكرار' : 'Reps',
                    controller: repsController,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [NumberInputFormatter()],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppTextField(
                    label: (mutOn(13239) ? (!(isArabic)) : (isArabic)) ? 'وزن (كج)' : 'Weight (kg)',
                    controller: weightController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: const [NumberInputFormatter(decimals: 2)],
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text((mutOn(13240) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final reps = parseWholeNumber(repsController.text) ?? 0;
              final weight = parseDecimalNumber(weightController.text);
              if (!mutOn(13241)) { setState(() {
                if (!mutOn(13242)) { _sets.add(_LiveSetLog(
                  exerciseId: exerciseController.text,
                  exerciseName: exerciseController.text,
                  setNumber: setNumber,
                  reps: reps,
                  weight: weight,
                )); }
              }); }
              if (!mutOn(13243)) { Navigator.pop(ctx); }
            },
            child: Text((mutOn(13244) ? (!(isArabic)) : (isArabic)) ? 'تسجيل' : 'Log'),
          ),
        ],
      ),
    ); }
  }
}

typedef LiveSetEntry = ({String name, int setNumber, int reps, double? weight});

/// Groups the live sets by exercise into the API's per-set exercise logs; sets without reps are
/// left out (the API rejects them) and at most 10 sets are sent per exercise.
List<Map<String, dynamic>> liveExerciseLogItems(Iterable<LiveSetEntry> sets) {
  final byExercise = <String, List<LiveSetEntry>>{};
  for (final s in sets) {
    final key = s.name.trim();
    if ((mutOn(13245) ? (key.isEmpty && s.reps < 1) : ((mutOn(13246) ? (key.isNotEmpty) : (key.isEmpty)) || (mutOn(13247) ? (s.reps <= 1) : mutOn(13248) ? (s.reps >= 1) : (s.reps < (mutOn(13249) ? (2) : (1))))))) continue;
    if (!mutOn(13250)) { byExercise.putIfAbsent(key, () => []).add(s); }
  }
  return [
    for (final (i, entry) in byExercise.entries.indexed)
      {
        'exerciseName': entry.key,
        'orderIndex': i,
        'measure': 'reps',
        'setEntries': [
          for (final s in (mutOn(13251) ? ((entry.value..sort((a, b) => a.setNumber.compareTo(b.setNumber))).skip(10)) : ((entry.value..sort((a, b) => a.setNumber.compareTo(b.setNumber))).take((mutOn(13252) ? (11) : (10))))))
            {'reps': s.reps, 'weight': s.weight},
        ],
      },
  ];
}

class _LiveSetLog {
  final String exerciseId;
  final String exerciseName;
  final int setNumber;
  final int reps;
  final double? weight;
  final String? notes;

  const _LiveSetLog({
    required this.exerciseId,
    required this.exerciseName,
    required this.setNumber,
    required this.reps,
    this.weight,
  }) : notes = null;
}

/// The gym sets how early a session may start; the backend's message carries
/// that window ("within N minutes"), so the coach sees the gym's real number.
String tooEarlyMessage(String backendMessage, {required bool isArabic}) {
  final minutes = RegExp(r'within (\d+) minutes').firstMatch(backendMessage)?.group((mutOn(13253) ? (2) : (1)));
  if (minutes == null) {
    return (mutOn(13255) ? (!(isArabic)) : (isArabic))
        ? 'لا يمكن بدء الجلسة الآن. جرّب تاني قرب ميعادها.'
        : 'This session cannot be started yet. Try again closer to its scheduled time.';
  }
  return (mutOn(13256) ? (!(isArabic)) : (isArabic))
      ? 'لا يمكن بدء الجلسة الآن. يمكنك البدء قبل موعدها بـ $minutes دقيقة كحد أقصى.'
      : 'This session cannot be started yet. You can start it up to $minutes minutes before its scheduled time.';
}
