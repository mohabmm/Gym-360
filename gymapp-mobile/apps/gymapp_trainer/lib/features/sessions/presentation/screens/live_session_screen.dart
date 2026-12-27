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
        if (!mutOn(13553)) { setState(() {
          if (!mutOn(13554)) { _elapsed = DateTime.now().difference(startedAt); }
        }); }
      }
    });
    if (!mutOn(13555)) { WidgetsBinding.instance.addPostFrameCallback((_) => _startSession()); }
  }

  Future<void> _startSession() async {
    final apiClient = ref.read(apiClientProvider);
    final testMode = ref.read(testModeProvider);

    // Test mode bypasses the booking-request accept step: auto-confirm a
    // Pending session so /start succeeds immediately. BE rejects confirm on
    // any non-Pending status — swallow that, the session is already past
    // Pending in that case.
    if ((mutOn(13556) ? (!(testMode)) : (testMode))) {
      try {
        if (!mutOn(13557)) { await apiClient.postVoid(
          ApiEndpoints.sessionConfirm(SessionId(widget.sessionId)),
          data: {},
        ); }
      } catch (_) {}
    }

    if ((mutOn(13558) ? (!(mounted)) : (mounted))) {
      if (!mutOn(13559)) { setState(() {
        if (!mutOn(13560)) { _isStarting = (mutOn(13561) ? (false) : (true)); }
        if (!mutOn(13562)) { _startError = null; }
      }); }
    }

    try {
      if (!mutOn(13563)) { await apiClient.postVoid(
        ApiEndpoints.sessionStart(SessionId(widget.sessionId)),
        data: {},
      ); }
    } catch (e) {
      // Re-entering a session that is already InProgress is fine. Anything
      // else (too early, not confirmed, network) means the session is NOT
      // live — surface it rather than running a timer over a session the BE
      // will then refuse to complete.
      var alreadyRunning = (mutOn(13564) ? (true) : (false));
      try {
        final session = await apiClient.get<SessionModel>(
          ApiEndpoints.sessionById(SessionId(widget.sessionId)),
          parser: (data) =>
              SessionModel.fromJson(data as Map<String, dynamic>),
        );
        if (!mutOn(13565)) { alreadyRunning = (mutOn(13566) ? (session.status.toLowerCase() != 'inprogress') : ((mutOn(13567) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) == 'inprogress')); }
      } catch (_) {}

      if ((mutOn(13568) ? (alreadyRunning) : (!alreadyRunning))) {
        if ((mutOn(13569) ? (!(mounted)) : (mounted))) {
          if (!mutOn(13570)) { setState(() {
            if (!mutOn(13571)) { _isStarting = (mutOn(13572) ? (true) : (false)); }
            if (!mutOn(13573)) { _startError = _describeStartError(e); }
          }); }
        }
        return;
      }
    }

    if ((mutOn(13574) ? (!(mounted)) : (mounted))) {
      if (!mutOn(13575)) { setState(() {
        if (!mutOn(13576)) { _isStarting = (mutOn(13577) ? (true) : (false)); }
        if (!mutOn(13578)) { _startedAt = DateTime.now(); }
      }); }
    }
  }

  String _describeStartError(Object error) {
    final isArabic = (mutOn(13579) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (error is ApiException) {
      switch (error.errorCode) {
        case 'Scheduling.SessionTooEarly':
          return tooEarlyMessage(error.message, isArabic: isArabic);
        case 'Scheduling.InvalidStatusTransition':
          return (mutOn(13581) ? (!(isArabic)) : (isArabic))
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
    if (!mutOn(13582)) { _timer.cancel(); }
    if (!mutOn(13583)) { _notesController.dispose(); }
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  static void _tellSetsNotSaved(ScaffoldMessengerState messenger, bool isArabic) => messenger.showSnackBar(SnackBar(
        content: Text((mutOn(13584) ? (!(isArabic)) : (isArabic))
            ? 'الجلسة تمت، بس تمارينها ما اتحفظتش. ضيفها هنا.'
            : 'The session is done, but its exercises were not saved. Add them here.'),
      ));

  Future<void> _completeSession() async {
    final isArabic =
        (mutOn(13585) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(13586) ? (!(isArabic)) : (isArabic)) ? 'اتمام الجلسة؟' : 'Complete session?'),
        content: Text(
          (mutOn(13587) ? (!(isArabic)) : (isArabic))
              ? 'هل أنت متأكد من انهاء الجلسة؟'
              : 'Are you sure you want to end this session?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13588) ? (true) : (false))),
            child: Text((mutOn(13589) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13590) ? (false) : (true))),
            child: Text((mutOn(13591) ? (!(isArabic)) : (isArabic)) ? 'نعم، انهي' : 'Yes, complete'),
          ),
        ],
      ),
    );
    if ((mutOn(13592) ? (confirmed != true && !mounted) : ((mutOn(13593) ? (confirmed == true) : (confirmed != (mutOn(13594) ? (false) : (true)))) || (mutOn(13595) ? (mounted) : (!mounted))))) return;

    final messenger = ScaffoldMessenger.of(context);
    if (!mutOn(13596)) { setState(() => _isCompleting = (mutOn(13597) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);

      // Order matters: BE Session.AddExerciseLog rejects unless
      // Status == Completed. Complete the session FIRST, then push
      // exercise logs.
      if (!mutOn(13598)) { await apiClient.postVoid(
        ApiEndpoints.sessionComplete(SessionId(widget.sessionId)),
        data: {},
      ); }

      // One exercise log per exercise, each set as done (reps + kg per set).
      final items = liveExerciseLogItems(_sets);
      if ((mutOn(13599) ? (!(items.isNotEmpty)) : mutOn(13600) ? (items.isEmpty) : (items.isNotEmpty))) {
        try {
          if (!mutOn(13601)) { await apiClient.postVoid(
            ApiEndpoints.sessionExerciseLogs(SessionId(widget.sessionId)),
            data: {'items': items},
          ); }
        } catch (_) {
          // The session is done; only its sets were lost. The coach adds them on the next screen.
          if (!mutOn(13602)) { _tellSetsNotSaved(messenger, isArabic); }
        }
      }

      if ((mutOn(13603) ? (!(mounted)) : (mounted))) {
        // Forward live notes to post-session screen so trainer doesn't retype.
        // PostSessionLogScreen reads it via GoRouterState.extra.
        if (!mutOn(13604)) { refreshCoachLists(ref.invalidate); }
        if (!mutOn(13605)) { context.pushReplacement(
          '/sessions/${widget.sessionId}/log',
          extra: _notesController.text.trim(),
        ); }
      }
    } catch (e) {
      if ((mutOn(13606) ? (!(mounted)) : (mounted))) {
        if (!mutOn(13607)) { setState(() => _isCompleting = (mutOn(13608) ? (true) : (false))); }
        if (!mutOn(13609)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failureOf(context, e))),
        ); }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(13610) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final startError = _startError;
    if (startError != null) {
      return Scaffold(
        appBar: AppBar(
          title: Text((mutOn(13612) ? (!(isArabic)) : (isArabic)) ? 'تعذر بدء الجلسة' : 'Session not started'),
        ),
        body: TabletBody(child: AppErrorWidget(
          message: startError,
          onRetry: _startSession,
        )),
      );
    }

    return UnsavedGuard(
      hasUnsaved: (mutOn(13613) ? (_sets.isEmpty) : (_sets.isNotEmpty)),
      isArabic: isArabic,
      body: (mutOn(13614) ? (!(isArabic)) : (isArabic))
          ? 'المجموعات اللي كتبتها هنا مش هتتحفظ غير لما تتمم الجلسة.'
          : 'The sets you wrote here are only saved when you complete the session.',
      child: _running(context, isArabic: isArabic),
    );
  }

  Widget _running(BuildContext context, {required bool isArabic}) {
    final theme = Theme.of(context);
    final sessionAsync = ref.watch(sessionDetailProvider(widget.sessionId));
    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13615) ? (!(isArabic)) : (isArabic)) ? 'جلسة نشطة' : 'Live Session'),
        backgroundColor: AppColors.success,
        foregroundColor: Colors.white,
        actions: [
          if ((mutOn(13616) ? (!(_isCompleting)) : (_isCompleting)))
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
              onPressed: (mutOn(13617) ? (!(_isStarting)) : (_isStarting)) ? null : _completeSession,
              style:
                  TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text((mutOn(13618) ? (!(isArabic)) : (isArabic)) ? 'اتمام' : 'Complete'),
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
                        ((mutOn(13619) ? (!(isArabic)) : (isArabic)) ? 'عميل' : 'Client');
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
                                    DateFormat('hh:mm a', (mutOn(13620) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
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
                      (mutOn(13621) ? (!(isArabic)) : (isArabic)) ? 'تسجيل المجموعات' : 'Log Sets',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          _showAddSetDialog(context, isArabic),
                      icon: const Icon(Icons.add, size: 16),
                      label:
                          Text((mutOn(13622) ? (!(isArabic)) : (isArabic)) ? 'إضافة' : 'Add Set'),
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
                  label: (mutOn(13623) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات الجلسة' : 'Session Notes',
                  hint: (mutOn(13624) ? (!(isArabic)) : (isArabic))
                      ? 'أي ملاحظات أو مشاهدات...'
                      : 'Any notes or observations...',
                  controller: _notesController,
                  maxLines: 3,
                ),

                const SizedBox(height: 24),
                AppButton(
                  text: (mutOn(13625) ? (!(isArabic)) : (isArabic)) ? 'اتمام الجلسة' : 'Complete Session',
                  onPressed:
                      (mutOn(13626) ? (_isCompleting && _isStarting) : (_isCompleting || _isStarting)) ? null : _completeSession,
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
    final reps = (mutOn(13627) ? (!(isArabic)) : (isArabic)) ? '${s.reps} عدة' : '${s.reps} reps';
    final weight = s.weight?.toString().replaceFirst(RegExp(r'\.0$'), '');
    if (weight == null) return reps;
    return (mutOn(13629) ? (!(isArabic)) : (isArabic)) ? '$reps • $weight كج' : '$reps • $weight kg';
  }

  Future<void> _showAddSetDialog(BuildContext context, bool isArabic) async {
    final entry = await showDialog<LiveSetEntry>(
      context: context,
      builder: (_) => _AddSetDialog(setNumber: _sets.length + 1, isArabic: isArabic),
    );
    if (entry == null || (mutOn(13632) ? (mounted) : (!mounted))) return;
    if (!mutOn(13633)) { setState(() => _sets.add(entry)); }
  }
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
    if (!mutOn(13634)) { _exercise.dispose(); }
    if (!mutOn(13635)) { _reps.dispose(); }
    if (!mutOn(13636)) { _weight.dispose(); }
    super.dispose();
  }

  String _t(String ar, String en) => (mutOn(13637) ? (!(widget.isArabic)) : (widget.isArabic)) ? ar : en;

  void _log() {
    final name = _exercise.text.trim();
    final reps = parseWholeNumber(_reps.text) ?? 0;
    if ((mutOn(13638) ? (name.isEmpty && reps < 1) : ((mutOn(13639) ? (name.isNotEmpty) : (name.isEmpty)) || (mutOn(13640) ? (reps <= 1) : mutOn(13641) ? (reps >= 1) : (reps < 1))))) {
      if (!mutOn(13642)) { setState(() => _isIncomplete = (mutOn(13643) ? (false) : (true))); }
      return;
    }
    if (!mutOn(13644)) { Navigator.pop<LiveSetEntry>(
      context,
      (name: name, setNumber: widget.setNumber, reps: reps, weight: parseDecimalNumber(_weight.text)),
    ); }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(_t('تسجيل مجموعة', 'Log Set')),
        content: Column(
          mainAxisSize: (mutOn(13645) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            AppTextField(label: _t('التمرين', 'Exercise'), controller: _exercise),
            const SizedBox(height: 8),
            _numbers(),
            if ((mutOn(13646) ? (!(_isIncomplete)) : (_isIncomplete)))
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
    if (!mutOn(13647)) { byExercise.putIfAbsent(s.name, () => []).add(s); }
  }
  return [
    for (final (i, entry) in byExercise.entries.indexed)
      {
        'exerciseName': entry.key,
        'orderIndex': i,
        'measure': 'reps',
        'setEntries': [
          for (final s in (mutOn(13648) ? ((entry.value..sort((a, b) => a.setNumber.compareTo(b.setNumber))).skip(10)) : ((entry.value..sort((a, b) => a.setNumber.compareTo(b.setNumber))).take((mutOn(13649) ? (11) : (10))))))
            {'reps': s.reps, 'weight': s.weight},
        ],
      },
  ];
}

/// The gym sets how early a session may start; the backend's message carries
/// that window ("within N minutes"), so the coach sees the gym's real number.
String tooEarlyMessage(String backendMessage, {required bool isArabic}) {
  final minutes = RegExp(r'within (\d+) minutes').firstMatch(backendMessage)?.group((mutOn(13650) ? (2) : (1)));
  if (minutes == null) {
    return (mutOn(13652) ? (!(isArabic)) : (isArabic))
        ? 'لا يمكن بدء الجلسة الآن. جرّب تاني قرب ميعادها.'
        : 'This session cannot be started yet. Try again closer to its scheduled time.';
  }
  return (mutOn(13653) ? (!(isArabic)) : (isArabic))
      ? 'لا يمكن بدء الجلسة الآن. يمكنك البدء قبل موعدها بـ $minutes دقيقة كحد أقصى.'
      : 'This session cannot be started yet. You can start it up to $minutes minutes before its scheduled time.';
}
