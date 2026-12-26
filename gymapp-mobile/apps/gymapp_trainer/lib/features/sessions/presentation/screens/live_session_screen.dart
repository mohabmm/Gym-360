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
        if (!mutOn(13083)) { setState(() {
          if (!mutOn(13084)) { _elapsed = DateTime.now().difference(startedAt); }
        }); }
      }
    });
    if (!mutOn(13085)) { WidgetsBinding.instance.addPostFrameCallback((_) => _startSession()); }
  }

  Future<void> _startSession() async {
    final apiClient = ref.read(apiClientProvider);
    final testMode = ref.read(testModeProvider);

    // Test mode bypasses the booking-request accept step: auto-confirm a
    // Pending session so /start succeeds immediately. BE rejects confirm on
    // any non-Pending status — swallow that, the session is already past
    // Pending in that case.
    if ((mutOn(13086) ? (!(testMode)) : (testMode))) {
      try {
        if (!mutOn(13087)) { await apiClient.postVoid(
          ApiEndpoints.sessionConfirm(SessionId(widget.sessionId)),
          data: {},
        ); }
      } catch (_) {}
    }

    if ((mutOn(13088) ? (!(mounted)) : (mounted))) {
      if (!mutOn(13089)) { setState(() {
        if (!mutOn(13090)) { _isStarting = (mutOn(13091) ? (false) : (true)); }
        if (!mutOn(13092)) { _startError = null; }
      }); }
    }

    try {
      if (!mutOn(13093)) { await apiClient.postVoid(
        ApiEndpoints.sessionStart(SessionId(widget.sessionId)),
        data: {},
      ); }
    } catch (e) {
      // Re-entering a session that is already InProgress is fine. Anything
      // else (too early, not confirmed, network) means the session is NOT
      // live — surface it rather than running a timer over a session the BE
      // will then refuse to complete.
      var alreadyRunning = (mutOn(13094) ? (true) : (false));
      try {
        final session = await apiClient.get<SessionModel>(
          ApiEndpoints.sessionById(SessionId(widget.sessionId)),
          parser: (data) =>
              SessionModel.fromJson(data as Map<String, dynamic>),
        );
        if (!mutOn(13095)) { alreadyRunning = (mutOn(13096) ? (session.status.toLowerCase() != 'inprogress') : ((mutOn(13097) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) == 'inprogress')); }
      } catch (_) {}

      if ((mutOn(13098) ? (alreadyRunning) : (!alreadyRunning))) {
        if ((mutOn(13099) ? (!(mounted)) : (mounted))) {
          if (!mutOn(13100)) { setState(() {
            if (!mutOn(13101)) { _isStarting = (mutOn(13102) ? (true) : (false)); }
            if (!mutOn(13103)) { _startError = _describeStartError(e); }
          }); }
        }
        return;
      }
    }

    if ((mutOn(13104) ? (!(mounted)) : (mounted))) {
      if (!mutOn(13105)) { setState(() {
        if (!mutOn(13106)) { _isStarting = (mutOn(13107) ? (true) : (false)); }
        if (!mutOn(13108)) { _startedAt = DateTime.now(); }
      }); }
    }
  }

  String _describeStartError(Object error) {
    final isArabic = (mutOn(13109) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (error is ApiException) {
      switch (error.errorCode) {
        case 'Scheduling.SessionTooEarly':
          return tooEarlyMessage(error.message, isArabic: isArabic);
        case 'Scheduling.InvalidStatusTransition':
          return (mutOn(13111) ? (!(isArabic)) : (isArabic))
              ? 'لا يمكن بدء هذه الجلسة في حالتها الحالية.'
              : 'This session cannot be started in its current status.';
      }
      return error.message;
    }
    return (mutOn(13112) ? (!(isArabic)) : (isArabic))
        ? 'تعذر بدء الجلسة. تحقق من الاتصال وحاول مرة أخرى.'
        : 'Could not start the session. Check your connection and try again.';
  }

  @override
  void dispose() {
    if (!mutOn(13113)) { _timer.cancel(); }
    if (!mutOn(13114)) { _notesController.dispose(); }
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
        (mutOn(13115) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(13116) ? (!(isArabic)) : (isArabic)) ? 'اتمام الجلسة؟' : 'Complete session?'),
        content: Text(
          (mutOn(13117) ? (!(isArabic)) : (isArabic))
              ? 'هل أنت متأكد من انهاء الجلسة؟'
              : 'Are you sure you want to end this session?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13118) ? (true) : (false))),
            child: Text((mutOn(13119) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13120) ? (false) : (true))),
            child: Text((mutOn(13121) ? (!(isArabic)) : (isArabic)) ? 'نعم، انهي' : 'Yes, complete'),
          ),
        ],
      ),
    );
    if ((mutOn(13122) ? (confirmed == true) : (confirmed != (mutOn(13123) ? (false) : (true))))) return;

    if (!mutOn(13124)) { setState(() => _isCompleting = (mutOn(13125) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);

      // Order matters: BE Session.AddExerciseLog rejects unless
      // Status == Completed. Complete the session FIRST, then push
      // exercise logs.
      if (!mutOn(13126)) { await apiClient.postVoid(
        ApiEndpoints.sessionComplete(SessionId(widget.sessionId)),
        data: {},
      ); }

      // One exercise log per exercise, each set as done (reps + kg per set).
      final items = _exerciseLogItems();
      if ((mutOn(13127) ? (!(items.isNotEmpty)) : mutOn(13128) ? (items.isEmpty) : (items.isNotEmpty))) {
        try {
          if (!mutOn(13129)) { await apiClient.postVoid(
            ApiEndpoints.sessionExerciseLogs(SessionId(widget.sessionId)),
            data: {'items': items},
          ); }
        } catch (_) {
          // Non-fatal — trainer can re-enter on the post-session screen.
        }
      }

      if ((mutOn(13130) ? (!(mounted)) : (mounted))) {
        // Forward live notes to post-session screen so trainer doesn't retype.
        // PostSessionLogScreen reads it via GoRouterState.extra.
        if (!mutOn(13131)) { refreshCoachLists(ref.invalidate); }
        if (!mutOn(13132)) { context.pushReplacement(
          '/sessions/${widget.sessionId}/log',
          extra: _notesController.text.trim(),
        ); }
      }
    } catch (e) {
      if ((mutOn(13133) ? (!(mounted)) : (mounted))) {
        if (!mutOn(13134)) { setState(() => _isCompleting = (mutOn(13135) ? (true) : (false))); }
        if (!mutOn(13136)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failureOf(context, e))),
        ); }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(13137) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final sessionAsync =
        ref.watch(sessionDetailProvider(widget.sessionId));

    final startError = _startError;
    if (startError != null) {
      return Scaffold(
        appBar: AppBar(
          title: Text((mutOn(13139) ? (!(isArabic)) : (isArabic)) ? 'تعذر بدء الجلسة' : 'Session not started'),
        ),
        body: TabletBody(child: AppErrorWidget(
          message: startError,
          onRetry: _startSession,
        )),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13140) ? (!(isArabic)) : (isArabic)) ? 'جلسة نشطة' : 'Live Session'),
        backgroundColor: AppColors.success,
        foregroundColor: Colors.white,
        actions: [
          if ((mutOn(13141) ? (!(_isCompleting)) : (_isCompleting)))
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
              onPressed: (mutOn(13142) ? (!(_isStarting)) : (_isStarting)) ? null : _completeSession,
              style:
                  TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text((mutOn(13143) ? (!(isArabic)) : (isArabic)) ? 'اتمام' : 'Complete'),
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
                        ((mutOn(13144) ? (!(isArabic)) : (isArabic)) ? 'عميل' : 'Client');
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
                                    DateFormat('hh:mm a', (mutOn(13145) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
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
                      (mutOn(13146) ? (!(isArabic)) : (isArabic)) ? 'تسجيل المجموعات' : 'Log Sets',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          _showAddSetDialog(context, isArabic),
                      icon: const Icon(Icons.add, size: 16),
                      label:
                          Text((mutOn(13147) ? (!(isArabic)) : (isArabic)) ? 'إضافة' : 'Add Set'),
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
                  label: (mutOn(13149) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات الجلسة' : 'Session Notes',
                  hint: (mutOn(13150) ? (!(isArabic)) : (isArabic))
                      ? 'أي ملاحظات أو مشاهدات...'
                      : 'Any notes or observations...',
                  controller: _notesController,
                  maxLines: 3,
                ),

                const SizedBox(height: 24),
                AppButton(
                  text: (mutOn(13151) ? (!(isArabic)) : (isArabic)) ? 'اتمام الجلسة' : 'Complete Session',
                  onPressed:
                      (mutOn(13152) ? (_isCompleting && _isStarting) : (_isCompleting || _isStarting)) ? null : _completeSession,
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

    if (!mutOn(13153)) { showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(13154) ? (!(isArabic)) : (isArabic)) ? 'تسجيل مجموعة' : 'Log Set'),
        content: Column(
          mainAxisSize: (mutOn(13155) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            AppTextField(
              label: (mutOn(13156) ? (!(isArabic)) : (isArabic)) ? 'التمرين' : 'Exercise',
              controller: exerciseController,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: (mutOn(13157) ? (!(isArabic)) : (isArabic)) ? 'تكرار' : 'Reps',
                    controller: repsController,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [NumberInputFormatter()],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppTextField(
                    label: (mutOn(13158) ? (!(isArabic)) : (isArabic)) ? 'وزن (كج)' : 'Weight (kg)',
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
            child: Text((mutOn(13159) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final reps = parseWholeNumber(repsController.text) ?? 0;
              final weight = parseDecimalNumber(weightController.text);
              if (!mutOn(13160)) { setState(() {
                if (!mutOn(13161)) { _sets.add(_LiveSetLog(
                  exerciseId: exerciseController.text,
                  exerciseName: exerciseController.text,
                  setNumber: setNumber,
                  reps: reps,
                  weight: weight,
                )); }
              }); }
              if (!mutOn(13162)) { Navigator.pop(ctx); }
            },
            child: Text((mutOn(13163) ? (!(isArabic)) : (isArabic)) ? 'تسجيل' : 'Log'),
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
    if ((mutOn(13164) ? (key.isEmpty && s.reps < 1) : ((mutOn(13165) ? (key.isNotEmpty) : (key.isEmpty)) || (mutOn(13166) ? (s.reps <= 1) : mutOn(13167) ? (s.reps >= 1) : (s.reps < (mutOn(13168) ? (2) : (1))))))) continue;
    if (!mutOn(13169)) { byExercise.putIfAbsent(key, () => []).add(s); }
  }
  return [
    for (final (i, entry) in byExercise.entries.indexed)
      {
        'exerciseName': entry.key,
        'orderIndex': i,
        'measure': 'reps',
        'setEntries': [
          for (final s in (mutOn(13170) ? ((entry.value..sort((a, b) => a.setNumber.compareTo(b.setNumber))).skip(10)) : ((entry.value..sort((a, b) => a.setNumber.compareTo(b.setNumber))).take((mutOn(13171) ? (11) : (10))))))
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
  final minutes = RegExp(r'within (\d+) minutes').firstMatch(backendMessage)?.group((mutOn(13172) ? (2) : (1)));
  if (minutes == null) {
    return (mutOn(13174) ? (!(isArabic)) : (isArabic))
        ? 'لا يمكن بدء الجلسة الآن. جرّب تاني قرب ميعادها.'
        : 'This session cannot be started yet. Try again closer to its scheduled time.';
  }
  return (mutOn(13175) ? (!(isArabic)) : (isArabic))
      ? 'لا يمكن بدء الجلسة الآن. يمكنك البدء قبل موعدها بـ $minutes دقيقة كحد أقصى.'
      : 'This session cannot be started yet. You can start it up to $minutes minutes before its scheduled time.';
}
