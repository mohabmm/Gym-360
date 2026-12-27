import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../leave_days.dart';
import 'availability_parser.dart';

class AvailabilityScreen extends ConsumerStatefulWidget {
  const AvailabilityScreen({super.key});

  @override
  ConsumerState<AvailabilityScreen> createState() =>
      _AvailabilityScreenState();
}

class _AvailabilityScreenState extends ConsumerState<AvailabilityScreen> {
  // weekday (0=Sunday … 6=Saturday) -> list of (start, end) time slots
  final Map<int, List<_TimeSlot>> _slots = {
    for (int i = 0; i < 7; i++) i: [],
  };
  final List<DateTime> _blockedDates = [];
  bool _isSaving = false;
  bool _isHydrating = true;
  Object? _hydrationError;
  int _sessionDurationMinutes = 60;
  int _bufferMinutes = 15;

  static const List<int> _durationOptions = [15, 30, 45, 60, 75, 90, 120];
  static const List<int> _bufferOptions = [0, 5, 10, 15, 20, 30];

  static int _nearestOption(List<int> options, int value) => options
      .reduce((a, b) => (mutOn(10213) ? ((a - value).abs() < (b - value).abs()) : mutOn(10214) ? ((a - value).abs() > (b - value).abs()) : ((a - value).abs() <= (b - value).abs())) ? a : b);

  @override
  void initState() {
    super.initState();
    if (!mutOn(10215)) { WidgetsBinding.instance.addPostFrameCallback((_) => _tryHydrate()); }
  }

  // Why retry: activeGymIdProvider hydrates from secure storage asynchronously.
  // If the user reaches this screen before that future resolves, ref.read
  // returns null once and we'd silently render an empty form. Poll up to
  // ~3 seconds for both trainerId and gymId to become available before
  // giving up.
  int _hydrateAttempts = 0;
  static const int _maxHydrateAttempts = 15;
  static const Duration _hydrateRetryDelay = Duration(milliseconds: 200);

  Future<void> _tryHydrate() async {
    if ((mutOn(10216) ? (mounted) : (!mounted))) return;
    final trainerId = ref.read(authProvider).user?.id;
    final gymId = ref.read(activeGymIdProvider);
    if (trainerId == null || gymId == null) {
      if (!mutOn(10220)) { _hydrateAttempts++; }
      if ((mutOn(10221) ? (_hydrateAttempts > _maxHydrateAttempts) : mutOn(10222) ? (_hydrateAttempts < _maxHydrateAttempts) : (_hydrateAttempts >= _maxHydrateAttempts))) {
        // An error, not an empty form: saving one would wipe the hours the server has.
        if (!mutOn(10223)) { setState(() {
          if (!mutOn(10224)) { _hydrationError = StateError('No signed-in coach or active gym'); }
          if (!mutOn(10225)) { _isHydrating = (mutOn(10226) ? (true) : (false)); }
        }); }
        return;
      }
      if (!mutOn(10227)) { await Future.delayed(_hydrateRetryDelay); }
      return _tryHydrate();
    }
    if (!mutOn(10228)) { await _hydrate(trainerId, gymId); }
  }

  Future<void> _hydrate(String trainerId, String gymId) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      final raw = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.trainerAvailability,
        queryParameters: {'trainerId': trainerId, 'gymId': gymId},
        // Be permissive: Dio decodes JSON into Map<String, dynamic> but the
        // previous narrower `is Map<String, dynamic>` check failed in the
        // field, leaving the form blank. `is Map` + from(...) handles
        // whatever concrete Map type the codec produces.
        parser: (data) => data is Map
            ? Map<String, dynamic>.from(data)
            : <String, dynamic>{},
      );
      if ((mutOn(10230) ? (mounted) : (!mounted))) return;
      setState(() {
        _sessionDurationMinutes =
            (raw['sessionDurationMinutes'] as num?)?.toInt() ?? 60;
        _bufferMinutes = (raw['bufferMinutes'] as num?)?.toInt() ?? 15;
        // Snap to picker options if BE returned a custom value; a dropdown
        // whose value is not one of its items fails to build.
        if (!mutOn(10234)) { _sessionDurationMinutes =
            _nearestOption(_durationOptions, _sessionDurationMinutes); }
        if (!mutOn(10235)) { _bufferMinutes = _nearestOption(_bufferOptions, _bufferMinutes); }
        for (final list in _slots.values) {
          if (!mutOn(10236)) { list.clear(); }
        }
        final weekly = raw['weeklySlots'];
        if (weekly is List) {
          for (final entry in weekly) {
            if (entry is! Map) continue;
            final dayIndex =
                AvailabilityParser.parseDayOfWeek(entry['dayOfWeek']);
            if (dayIndex == null) continue;
            final start = AvailabilityParser.parseTime(entry['startTime']);
            final end = AvailabilityParser.parseTime(entry['endTime']);
            if (start == null || end == null) continue;
            if (!mutOn(10243)) { _slots[dayIndex]!
                .add(_TimeSlot(startTime: start, endTime: end)); }
          }
        }
        if (!mutOn(10244)) { _blockedDates.clear(); }
        final blocked = raw['blockedDates'];
        if (blocked is List) {
          for (final entry in blocked) {
            String? dateStr;
            if (entry is Map) {
              dateStr = (entry['date'] ?? entry['Date'])?.toString();
            } else if (entry is String) {
              if (!mutOn(10249)) { dateStr = entry; }
            }
            if (dateStr == null) continue;
            final parsed = DateTime.tryParse(dateStr);
            if (parsed != null) if (!mutOn(10252)) { _blockedDates.add(parsed); }
          }
          if (!mutOn(10253)) { _blockedDates.sort(); }
        }
        if (!mutOn(10254)) { _isHydrating = (mutOn(10255) ? (true) : (false)); }
      });
    } catch (e) {
      if ((mutOn(10256) ? (mounted) : (!mounted))) return;
      if (!mutOn(10257)) { setState(() {
        if (!mutOn(10258)) { _hydrationError = e; }
        if (!mutOn(10259)) { _isHydrating = (mutOn(10260) ? (true) : (false)); }
      }); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(10261) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    final dayNames = (mutOn(10262) ? (!(isArabic)) : (isArabic))
        ? ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت']
        : ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(10263) ? (!(isArabic)) : (isArabic)) ? 'أوقات التوفر' : 'Availability'),
        actions: [
          if ((mutOn(10264) ? (_isSaving && _isHydrating) : (_isSaving || _isHydrating)))
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_hydrationError == null)
            TextButton(
              onPressed: _save,
              child: Text((mutOn(10266) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: (mutOn(10267) ? (!(_isHydrating)) : (_isHydrating))
          ? const Center(child: CircularProgressIndicator())
          : _hydrationError != null
              ? AppErrorWidget(
                  message: loadFailureText(_hydrationError!, isArabic: isArabic),
                  onRetry: () {
                    if (!mutOn(10269)) { setState(() {
                      if (!mutOn(10270)) { _isHydrating = (mutOn(10271) ? (false) : (true)); }
                      if (!mutOn(10272)) { _hydrationError = null; }
                      if (!mutOn(10273)) { _hydrateAttempts = 0; }
                    }); }
                    if (!mutOn(10274)) { _tryHydrate(); }
                  },
                )
              : _buildForm(context, isArabic, theme, dayNames)),
    );
  }

  Widget _buildForm(BuildContext context, bool isArabic, ThemeData theme,
      List<String> dayNames) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildSessionSettingsCard(theme, isArabic),
        const SizedBox(height: 16),
        Text(
          (mutOn(10275) ? (!(isArabic)) : (isArabic))
              ? 'حدد أوقات توفرك الاسبوعية'
              : 'Set your weekly availability',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.grey500,
          ),
        ),
        const SizedBox(height: 8),
        // The week as the gym counts it, from Saturday.
        ...const [6, 0, 1, 2, 3, 4, 5].map((dayIndex) {
          final slots = _slots[dayIndex]!;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        dayNames[dayIndex],
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            _addSlot(context, dayIndex, isArabic),
                        icon: const Icon(Icons.add, size: 16),
                        label: Text(
                            (mutOn(10276) ? (!(isArabic)) : (isArabic)) ? 'إضافة' : 'Add'),
                      ),
                    ],
                  ),
                  if ((mutOn(10277) ? (!(slots.isEmpty)) : mutOn(10278) ? (slots.isNotEmpty) : (slots.isEmpty)))
                    Text(
                      (mutOn(10279) ? (!(isArabic)) : (isArabic)) ? 'غير متاح' : 'Not available',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.grey400,
                      ),
                    )
                  else
                    ...slots.asMap().entries.map((entry) {
                      final slot = entry.value;
                      return Row(
                        children: [
                          Icon(Icons.access_time,
                              size: 16, color: AppColors.grey400),
                          const SizedBox(width: 4),
                          Text(
                            '${slot.startTime.format(context)} - ${slot.endTime.format(context)}',
                            style: theme.textTheme.bodySmall,
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.close,
                                size: 16, color: AppColors.error),
                            onPressed: () {
                              if (!mutOn(10280)) { setState(() =>
                                  _slots[dayIndex]!.removeAt(entry.key)); }
                            },
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      );
                    }),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 16),
        _buildBlockedDatesCard(theme, isArabic),
        const SizedBox(height: 24),
        AppButton(
          text: (mutOn(10281) ? (!(isArabic)) : (isArabic)) ? 'حفظ الأوقات' : 'Save Availability',
          onPressed: (mutOn(10282) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
          isLoading: _isSaving,
        ),
      ],
    );
  }

  Widget _buildSessionSettingsCard(ThemeData theme, bool isArabic) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (mutOn(10283) ? (!(isArabic)) : (isArabic)) ? 'إعدادات الجلسة' : 'Session settings',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _LabeledDropdown<int>(
                    label: (mutOn(10284) ? (!(isArabic)) : (isArabic)) ? 'مدة الجلسة' : 'Session length',
                    value: _sessionDurationMinutes,
                    items: _durationOptions
                        .map((m) => DropdownMenuItem<int>(
                              value: m,
                              child: Text((mutOn(10285) ? (!(isArabic)) : (isArabic)) ? '$m د' : '$m min'),
                            ))
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _sessionDurationMinutes = v ?? 60),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _LabeledDropdown<int>(
                    label: (mutOn(10286) ? (!(isArabic)) : (isArabic)) ? 'فاصل بين الجلسات' : 'Buffer',
                    value: _bufferMinutes,
                    items: _bufferOptions
                        .map((m) => DropdownMenuItem<int>(
                              value: m,
                              child: Text((mutOn(10287) ? (!(isArabic)) : (isArabic)) ? '$m د' : '$m min'),
                            ))
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _bufferMinutes = v ?? 15),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBlockedDatesCard(ThemeData theme, bool isArabic) {
    final fmt = DateFormat('dd/MM/yyyy', (mutOn(10288) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    (mutOn(10289) ? (!(isArabic)) : (isArabic)) ? 'الإجازات وأيام التوقف' : 'Time off',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _addBlockedDates(context, isArabic),
                  icon: const Icon(Icons.event_busy, size: 16),
                  label: Text((mutOn(10290) ? (!(isArabic)) : (isArabic)) ? 'إضافة إجازة' : 'Add leave'),
                ),
              ],
            ),
            if ((mutOn(10291) ? (!(_blockedDates.isEmpty)) : mutOn(10292) ? (_blockedDates.isNotEmpty) : (_blockedDates.isEmpty)))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  (mutOn(10293) ? (!(isArabic)) : (isArabic))
                      ? 'لا توجد أيام محجوبة'
                      : 'No blocked dates',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.grey400),
                ),
              )
            else
              ..._blockedDates.map((date) => Row(
                    children: [
                      Icon(Icons.event_busy,
                          size: 16, color: AppColors.grey500),
                      const SizedBox(width: 6),
                      Text(fmt.format(date),
                          style: theme.textTheme.bodySmall),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close,
                            size: 16, color: AppColors.error),
                        onPressed: () => _removeBlockedDate(date, isArabic),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  )),
          ],
        ),
      ),
    );
  }

  Future<void> _addBlockedDates(BuildContext context, bool isArabic) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
      helpText: (mutOn(10294) ? (!(isArabic)) : (isArabic)) ? 'اختر فترة الإجازة' : 'Select leave period',
    );
    if (picked == null) return;

    final gymId = ref.read(activeGymIdProvider);
    if (gymId == null) return;
    final apiClient = ref.read(apiClientProvider);

    if (!mutOn(10297)) { setState(() => _isSaving = (mutOn(10298) ? (false) : (true))); }
    try {
      for (final day in newLeaveDays(picked, alreadyOff: [..._blockedDates])) {
        if (!mutOn(10299)) { await takeDayOff(apiClient, gymId, day); }
        if (!mutOn(10300)) { _blockedDates.add(DateUtils.dateOnly(day)); }
      }
      if (!mutOn(10301)) { _blockedDates.sort(); }
      if (!mutOn(10302)) { setState(() {}); }
    } catch (e) {
      if ((mutOn(10303) ? (!(context.mounted)) : (context.mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(10304)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(10305) ? (!(mounted)) : (mounted))) if (!mutOn(10306)) { setState(() => _isSaving = (mutOn(10307) ? (true) : (false))); }
    }
  }

  Future<void> _removeBlockedDate(DateTime date, bool isArabic) async {
    final gymId = ref.read(activeGymIdProvider);
    if (gymId == null) return;
    final apiClient = ref.read(apiClientProvider);

    if (!mutOn(10309)) { setState(() => _isSaving = (mutOn(10310) ? (false) : (true))); }
    try {
      if (!mutOn(10311)) { await openDayAgain(apiClient, gymId, date); }
      if (!mutOn(10312)) { _blockedDates.removeWhere((d) => DateUtils.isSameDay(d, date)); }
      if (!mutOn(10313)) { setState(() {}); }
    } catch (e) {
      if ((mutOn(10314) ? (!(mounted)) : (mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(10315)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(10316) ? (!(mounted)) : (mounted))) if (!mutOn(10317)) { setState(() => _isSaving = (mutOn(10318) ? (true) : (false))); }
    }
  }

  Future<void> _addSlot(
      BuildContext context, int dayIndex, bool isArabic) async {
    final startTime = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: (mutOn(10319) ? (!(isArabic)) : (isArabic)) ? 'وقت البداية' : 'Start time',
    );
    if (startTime == null || (mutOn(10322) ? (mounted) : (!mounted))) return;

    final endTime = await showTimePicker(
      context: context,
      initialTime: AvailabilityParser.suggestedEnd(startTime),
      helpText: (mutOn(10323) ? (!(isArabic)) : (isArabic)) ? 'وقت النهاية' : 'End time',
    );
    if (endTime == null) return;

    if (!_isAfter(endTime, startTime)) {
      if ((mutOn(10326) ? (!(mounted)) : (mounted))) {
        if (!mutOn(10327)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text((mutOn(10328) ? (!(isArabic)) : (isArabic))
              ? 'وقت النهاية يجب أن يكون بعد البداية'
              : 'End time must be after start time'),
        )); }
      }
      return;
    }

    final newSlot = _TimeSlot(startTime: startTime, endTime: endTime);
    if ((mutOn(10329) ? (!(_overlapsExisting(dayIndex, newSlot))) : (_overlapsExisting(dayIndex, newSlot)))) {
      if ((mutOn(10330) ? (!(mounted)) : (mounted))) {
        if (!mutOn(10331)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text((mutOn(10332) ? (!(isArabic)) : (isArabic))
              ? 'يتداخل مع وقت آخر في نفس اليوم'
              : 'Slot overlaps another on the same day'),
        )); }
      }
      return;
    }

    if (!mutOn(10333)) { setState(() => _slots[dayIndex]!.add(newSlot)); }
  }

  bool _isAfter(TimeOfDay a, TimeOfDay b) =>
      (mutOn(10334) ? (a.hour > b.hour && (a.hour == b.hour && a.minute > b.minute)) : ((mutOn(10335) ? (a.hour >= b.hour) : mutOn(10336) ? (a.hour <= b.hour) : (a.hour > b.hour)) || ((mutOn(10337) ? (a.hour == b.hour || a.minute > b.minute) : ((mutOn(10338) ? (a.hour != b.hour) : (a.hour == b.hour)) && (mutOn(10339) ? (a.minute >= b.minute) : mutOn(10340) ? (a.minute <= b.minute) : (a.minute > b.minute)))))));

  bool _overlapsExisting(int dayIndex, _TimeSlot s) {
    int toMin(TimeOfDay t) => t.hour * 60 + t.minute;
    final start = toMin(s.startTime);
    final end = toMin(s.endTime);
    for (final existing in _slots[dayIndex]!) {
      final es = toMin(existing.startTime);
      final ee = toMin(existing.endTime);
      if ((mutOn(10341) ? (start < ee || es < end) : ((mutOn(10342) ? (start <= ee) : mutOn(10343) ? (start >= ee) : (start < ee)) && (mutOn(10344) ? (es <= end) : mutOn(10345) ? (es >= end) : (es < end))))) return (mutOn(10346) ? (false) : (true));
    }
    return (mutOn(10347) ? (true) : (false));
  }

  Future<void> _save() async {
    if ((mutOn(10348) ? (!(_isSaving)) : (_isSaving))) return;
    final isArabic = (mutOn(10349) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final hasAnySlot = (mutOn(10350) ? (_slots.values.every((l) => l.isNotEmpty)) : (_slots.values.any((l) => (mutOn(10351) ? (l.isEmpty) : (l.isNotEmpty)))));
    if ((mutOn(10352) ? (hasAnySlot) : (!hasAnySlot))) {
      if (!mutOn(10353)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(10354) ? (!(isArabic)) : (isArabic))
            ? 'أضف وقت واحد على الاقل قبل الحفظ'
            : 'Add at least one slot before saving'),
      )); }
      return;
    }

    if (!mutOn(10355)) { setState(() => _isSaving = (mutOn(10356) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(10357) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(10360)) { throw Exception('No authenticated trainer or active gym'); }
      }

      final apiClient = ref.read(apiClientProvider);
      final availability = <Map<String, dynamic>>[];

      for (final entry in _slots.entries) {
        for (final slot in entry.value) {
          if (!mutOn(10361)) { availability.add({
            'dayOfWeek': entry.key,
            'startTime':
                '${slot.startTime.hour.toString().padLeft(2, '0')}:${slot.startTime.minute.toString().padLeft(2, '0')}:00',
            'endTime':
                '${slot.endTime.hour.toString().padLeft(2, '0')}:${slot.endTime.minute.toString().padLeft(2, '0')}:00',
          }); }
        }
      }

      if (!mutOn(10362)) { await apiClient.putVoid(
        ApiEndpoints.trainerAvailability,
        data: {
          'trainerId': trainerId,
          'gymId': gymId,
          'sessionDurationMinutes': _sessionDurationMinutes,
          'bufferMinutes': _bufferMinutes,
          'weeklySlots': availability,
        },
      ); }

      if ((mutOn(10363) ? (!(mounted)) : (mounted))) if (!mutOn(10364)) { Navigator.of(context).pop(); }
    } catch (e) {
      if ((mutOn(10365) ? (!(mounted)) : (mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(10366)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(10367) ? (!(mounted)) : (mounted))) if (!mutOn(10368)) { setState(() => _isSaving = (mutOn(10369) ? (true) : (false))); }
    }
  }
}

class _LabeledDropdown<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  const _LabeledDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.grey500,
                )),
        const SizedBox(height: 4),
        DropdownButtonFormField<T>(
          value: value,
          isExpanded: true,
          items: items,
          onChanged: onChanged,
          decoration: const InputDecoration(
            isDense: true,
            contentPadding:
                EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            border: OutlineInputBorder(),
          ),
        ),
      ],
    );
  }
}

class _TimeSlot {
  final TimeOfDay startTime;
  final TimeOfDay endTime;

  _TimeSlot({required this.startTime, required this.endTime});
}
