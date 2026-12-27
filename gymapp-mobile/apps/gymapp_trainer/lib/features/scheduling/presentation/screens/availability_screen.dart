import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../providers/scheduling_providers.dart';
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
      .reduce((a, b) => (mutOn(10373) ? ((a - value).abs() < (b - value).abs()) : mutOn(10374) ? ((a - value).abs() > (b - value).abs()) : ((a - value).abs() <= (b - value).abs())) ? a : b);

  @override
  void initState() {
    super.initState();
    if (!mutOn(10375)) { WidgetsBinding.instance.addPostFrameCallback((_) => _tryHydrate()); }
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
    if ((mutOn(10376) ? (mounted) : (!mounted))) return;
    final trainerId = ref.read(authProvider).user?.id;
    final gymId = ref.read(activeGymIdProvider);
    if (trainerId == null || gymId == null) {
      if (!mutOn(10380)) { _hydrateAttempts++; }
      if ((mutOn(10381) ? (_hydrateAttempts > _maxHydrateAttempts) : mutOn(10382) ? (_hydrateAttempts < _maxHydrateAttempts) : (_hydrateAttempts >= _maxHydrateAttempts))) {
        if ((mutOn(10383) ? (!(mounted)) : (mounted))) if (!mutOn(10384)) { setState(() => _isHydrating = (mutOn(10385) ? (true) : (false))); }
        return;
      }
      if (!mutOn(10386)) { await Future.delayed(_hydrateRetryDelay); }
      return _tryHydrate();
    }
    if (!mutOn(10387)) { await _hydrate(trainerId, gymId); }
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
      if ((mutOn(10389) ? (mounted) : (!mounted))) return;
      setState(() {
        _sessionDurationMinutes =
            (raw['sessionDurationMinutes'] as num?)?.toInt() ?? 60;
        _bufferMinutes = (raw['bufferMinutes'] as num?)?.toInt() ?? 15;
        // Snap to picker options if BE returned a custom value; a dropdown
        // whose value is not one of its items fails to build.
        if (!mutOn(10393)) { _sessionDurationMinutes =
            _nearestOption(_durationOptions, _sessionDurationMinutes); }
        if (!mutOn(10394)) { _bufferMinutes = _nearestOption(_bufferOptions, _bufferMinutes); }
        for (final list in _slots.values) {
          if (!mutOn(10395)) { list.clear(); }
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
            if (!mutOn(10402)) { _slots[dayIndex]!
                .add(_TimeSlot(startTime: start, endTime: end)); }
          }
        }
        if (!mutOn(10403)) { _blockedDates.clear(); }
        final blocked = raw['blockedDates'];
        if (blocked is List) {
          for (final entry in blocked) {
            String? dateStr;
            if (entry is Map) {
              dateStr = (entry['date'] ?? entry['Date'])?.toString();
            } else if (entry is String) {
              if (!mutOn(10408)) { dateStr = entry; }
            }
            if (dateStr == null) continue;
            final parsed = DateTime.tryParse(dateStr);
            if (parsed != null) if (!mutOn(10411)) { _blockedDates.add(parsed); }
          }
          if (!mutOn(10412)) { _blockedDates.sort(); }
        }
        if (!mutOn(10413)) { _isHydrating = (mutOn(10414) ? (true) : (false)); }
      });
    } catch (e) {
      if ((mutOn(10415) ? (mounted) : (!mounted))) return;
      if (!mutOn(10416)) { setState(() {
        if (!mutOn(10417)) { _hydrationError = e; }
        if (!mutOn(10418)) { _isHydrating = (mutOn(10419) ? (true) : (false)); }
      }); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(10420) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    final dayNames = (mutOn(10421) ? (!(isArabic)) : (isArabic))
        ? ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت']
        : ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(10422) ? (!(isArabic)) : (isArabic)) ? 'أوقات التوفر' : 'Availability'),
        actions: [
          if ((mutOn(10423) ? (_isSaving && _isHydrating) : (_isSaving || _isHydrating)))
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            TextButton(
              onPressed: _save,
              child: Text((mutOn(10424) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: (mutOn(10425) ? (!(_isHydrating)) : (_isHydrating))
          ? const Center(child: CircularProgressIndicator())
          : _hydrationError != null
              ? AppErrorWidget(
                  message: loadFailureText(_hydrationError!, isArabic: isArabic),
                  onRetry: () {
                    if (!mutOn(10427)) { setState(() {
                      if (!mutOn(10428)) { _isHydrating = (mutOn(10429) ? (false) : (true)); }
                      if (!mutOn(10430)) { _hydrationError = null; }
                      if (!mutOn(10431)) { _hydrateAttempts = 0; }
                    }); }
                    if (!mutOn(10432)) { _tryHydrate(); }
                  },
                )
              : _buildForm(context, isArabic, theme, dayNames)),
    );
  }

  Widget _buildForm(BuildContext context, bool isArabic, ThemeData theme,
      List<String> dayNames) {
    return RefreshIndicator(
        onRefresh: () async => ref.invalidate(availabilitySlotsProvider),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildSessionSettingsCard(theme, isArabic),
            const SizedBox(height: 16),
            Text(
              (mutOn(10433) ? (!(isArabic)) : (isArabic))
                  ? 'حدد أوقات توفرك الاسبوعية'
                  : 'Set your weekly availability',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.grey500,
              ),
            ),
            const SizedBox(height: 8),
            ...List.generate(7, (dayIndex) {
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
                                (mutOn(10434) ? (!(isArabic)) : (isArabic)) ? 'إضافة' : 'Add'),
                          ),
                        ],
                      ),
                      if ((mutOn(10435) ? (!(slots.isEmpty)) : mutOn(10436) ? (slots.isNotEmpty) : (slots.isEmpty)))
                        Text(
                          (mutOn(10437) ? (!(isArabic)) : (isArabic)) ? 'غير متاح' : 'Not available',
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
                                  if (!mutOn(10438)) { setState(() =>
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
              text: (mutOn(10439) ? (!(isArabic)) : (isArabic)) ? 'حفظ الأوقات' : 'Save Availability',
              onPressed: (mutOn(10440) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
              isLoading: _isSaving,
            ),
          ],
        ),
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
              (mutOn(10441) ? (!(isArabic)) : (isArabic)) ? 'إعدادات الجلسة' : 'Session settings',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _LabeledDropdown<int>(
                    label: (mutOn(10442) ? (!(isArabic)) : (isArabic)) ? 'مدة الجلسة' : 'Session length',
                    value: _sessionDurationMinutes,
                    items: _durationOptions
                        .map((m) => DropdownMenuItem<int>(
                              value: m,
                              child: Text((mutOn(10443) ? (!(isArabic)) : (isArabic)) ? '$m د' : '$m min'),
                            ))
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _sessionDurationMinutes = v ?? 60),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _LabeledDropdown<int>(
                    label: (mutOn(10444) ? (!(isArabic)) : (isArabic)) ? 'فاصل بين الجلسات' : 'Buffer',
                    value: _bufferMinutes,
                    items: _bufferOptions
                        .map((m) => DropdownMenuItem<int>(
                              value: m,
                              child: Text((mutOn(10445) ? (!(isArabic)) : (isArabic)) ? '$m د' : '$m min'),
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
    final fmt = DateFormat('dd/MM/yyyy', (mutOn(10446) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  (mutOn(10447) ? (!(isArabic)) : (isArabic)) ? 'الاجازات وايام التوقف' : 'Time off',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                TextButton.icon(
                  onPressed: () => _addBlockedDates(context, isArabic),
                  icon: const Icon(Icons.event_busy, size: 16),
                  label: Text((mutOn(10448) ? (!(isArabic)) : (isArabic)) ? 'إضافة إجازة' : 'Add leave'),
                ),
              ],
            ),
            if ((mutOn(10449) ? (!(_blockedDates.isEmpty)) : mutOn(10450) ? (_blockedDates.isNotEmpty) : (_blockedDates.isEmpty)))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  (mutOn(10451) ? (!(isArabic)) : (isArabic))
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
      helpText: (mutOn(10452) ? (!(isArabic)) : (isArabic)) ? 'اختر فترة الإجازة' : 'Select leave period',
    );
    if (picked == null) return;

    final trainerId = ref.read(authProvider).user?.id;
    final gymId = ref.read(activeGymIdProvider);
    if ((mutOn(10454) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) return;
    final apiClient = ref.read(apiClientProvider);

    if (!mutOn(10457)) { setState(() => _isSaving = (mutOn(10458) ? (false) : (true))); }
    try {
      for (var day = picked.start;
          !day.isAfter(picked.end);
          day = day.add(const Duration(days: 1))) {
        // Skip duplicates so re-picking an existing range is a no-op rather
        // than a bunch of "DateAlreadyBlocked" 400s.
        if ((mutOn(10459) ? (!(_blockedDates.any((d) =>
            d.year == day.year && d.month == day.month && d.day == day.day))) : mutOn(10460) ? (_blockedDates.every((d) =>
            d.year == day.year && d.month == day.month && d.day == day.day)) : (_blockedDates.any((d) =>
            (mutOn(10461) ? (d.year == day.year && d.month == day.month || d.day == day.day) : ((mutOn(10462) ? (d.year == day.year || d.month == day.month) : ((mutOn(10463) ? (d.year != day.year) : (d.year == day.year)) && (mutOn(10464) ? (d.month != day.month) : (d.month == day.month)))) && (mutOn(10465) ? (d.day != day.day) : (d.day == day.day)))))))) {
          continue;
        }
        final dateStr = day.toIso8601String().split('T')[0];
        if (!mutOn(10466)) { await apiClient.postVoid(
          ApiEndpoints.blockDate,
          data: {
            'gymId': gymId,
            'date': dateStr,
            'autoNotifyClients': (mutOn(10467) ? (false) : (true)),
          },
        ); }
        if (!mutOn(10468)) { _blockedDates.add(DateTime(day.year, day.month, day.day)); }
      }
      if (!mutOn(10469)) { _blockedDates.sort(); }
      if (!mutOn(10470)) { setState(() {}); }
    } catch (e) {
      if ((mutOn(10471) ? (!(context.mounted)) : (context.mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(10472)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(10473) ? (!(mounted)) : (mounted))) if (!mutOn(10474)) { setState(() => _isSaving = (mutOn(10475) ? (true) : (false))); }
    }
  }

  Future<void> _removeBlockedDate(DateTime date, bool isArabic) async {
    final gymId = ref.read(activeGymIdProvider);
    if (gymId == null) return;
    final apiClient = ref.read(apiClientProvider);

    if (!mutOn(10477)) { setState(() => _isSaving = (mutOn(10478) ? (false) : (true))); }
    try {
      final dateStr = date.toIso8601String().split('T')[0];
      if (!mutOn(10479)) { await apiClient.postVoid(
        ApiEndpoints.unblockDate,
        data: {'gymId': gymId, 'date': dateStr},
      ); }
      if (!mutOn(10480)) { _blockedDates.removeWhere((d) =>
          (mutOn(10481) ? (d.year == date.year && d.month == date.month || d.day == date.day) : ((mutOn(10482) ? (d.year == date.year || d.month == date.month) : ((mutOn(10483) ? (d.year != date.year) : (d.year == date.year)) && (mutOn(10484) ? (d.month != date.month) : (d.month == date.month)))) && (mutOn(10485) ? (d.day != date.day) : (d.day == date.day))))); }
      if (!mutOn(10486)) { setState(() {}); }
    } catch (e) {
      if ((mutOn(10487) ? (!(mounted)) : (mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(10488)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(10489) ? (!(mounted)) : (mounted))) if (!mutOn(10490)) { setState(() => _isSaving = (mutOn(10491) ? (true) : (false))); }
    }
  }

  Future<void> _addSlot(
      BuildContext context, int dayIndex, bool isArabic) async {
    final startTime = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: (mutOn(10492) ? (!(isArabic)) : (isArabic)) ? 'وقت البداية' : 'Start time',
    );
    if (startTime == null || (mutOn(10495) ? (mounted) : (!mounted))) return;

    final endTime = await showTimePicker(
      context: context,
      initialTime: AvailabilityParser.suggestedEnd(startTime),
      helpText: (mutOn(10496) ? (!(isArabic)) : (isArabic)) ? 'وقت النهاية' : 'End time',
    );
    if (endTime == null) return;

    if (!_isAfter(endTime, startTime)) {
      if ((mutOn(10499) ? (!(mounted)) : (mounted))) {
        if (!mutOn(10500)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text((mutOn(10501) ? (!(isArabic)) : (isArabic))
              ? 'وقت النهاية يجب أن يكون بعد البداية'
              : 'End time must be after start time'),
        )); }
      }
      return;
    }

    final newSlot = _TimeSlot(startTime: startTime, endTime: endTime);
    if ((mutOn(10502) ? (!(_overlapsExisting(dayIndex, newSlot))) : (_overlapsExisting(dayIndex, newSlot)))) {
      if ((mutOn(10503) ? (!(mounted)) : (mounted))) {
        if (!mutOn(10504)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text((mutOn(10505) ? (!(isArabic)) : (isArabic))
              ? 'يتداخل مع وقت آخر في نفس اليوم'
              : 'Slot overlaps another on the same day'),
        )); }
      }
      return;
    }

    if (!mutOn(10506)) { setState(() => _slots[dayIndex]!.add(newSlot)); }
  }

  bool _isAfter(TimeOfDay a, TimeOfDay b) =>
      (mutOn(10507) ? (a.hour > b.hour && (a.hour == b.hour && a.minute > b.minute)) : ((mutOn(10508) ? (a.hour >= b.hour) : mutOn(10509) ? (a.hour <= b.hour) : (a.hour > b.hour)) || ((mutOn(10510) ? (a.hour == b.hour || a.minute > b.minute) : ((mutOn(10511) ? (a.hour != b.hour) : (a.hour == b.hour)) && (mutOn(10512) ? (a.minute >= b.minute) : mutOn(10513) ? (a.minute <= b.minute) : (a.minute > b.minute)))))));

  bool _overlapsExisting(int dayIndex, _TimeSlot s) {
    int toMin(TimeOfDay t) => t.hour * 60 + t.minute;
    final start = toMin(s.startTime);
    final end = toMin(s.endTime);
    for (final existing in _slots[dayIndex]!) {
      final es = toMin(existing.startTime);
      final ee = toMin(existing.endTime);
      if ((mutOn(10514) ? (start < ee || es < end) : ((mutOn(10515) ? (start <= ee) : mutOn(10516) ? (start >= ee) : (start < ee)) && (mutOn(10517) ? (es <= end) : mutOn(10518) ? (es >= end) : (es < end))))) return (mutOn(10519) ? (false) : (true));
    }
    return (mutOn(10520) ? (true) : (false));
  }

  Future<void> _save() async {
    if ((mutOn(10521) ? (!(_isSaving)) : (_isSaving))) return;
    final isArabic = (mutOn(10522) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final hasAnySlot = (mutOn(10523) ? (_slots.values.every((l) => l.isNotEmpty)) : (_slots.values.any((l) => (mutOn(10524) ? (l.isEmpty) : (l.isNotEmpty)))));
    if ((mutOn(10525) ? (hasAnySlot) : (!hasAnySlot))) {
      if (!mutOn(10526)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(10527) ? (!(isArabic)) : (isArabic))
            ? 'أضف وقت واحد على الاقل قبل الحفظ'
            : 'Add at least one slot before saving'),
      )); }
      return;
    }

    if (!mutOn(10528)) { setState(() => _isSaving = (mutOn(10529) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(10530) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(10533)) { throw Exception('No authenticated trainer or active gym'); }
      }

      final apiClient = ref.read(apiClientProvider);
      final availability = <Map<String, dynamic>>[];

      for (final entry in _slots.entries) {
        for (final slot in entry.value) {
          if (!mutOn(10534)) { availability.add({
            'dayOfWeek': entry.key,
            'startTime':
                '${slot.startTime.hour.toString().padLeft(2, '0')}:${slot.startTime.minute.toString().padLeft(2, '0')}:00',
            'endTime':
                '${slot.endTime.hour.toString().padLeft(2, '0')}:${slot.endTime.minute.toString().padLeft(2, '0')}:00',
          }); }
        }
      }

      if (!mutOn(10535)) { await apiClient.putVoid(
        ApiEndpoints.trainerAvailability,
        data: {
          'trainerId': trainerId,
          'gymId': gymId,
          'sessionDurationMinutes': _sessionDurationMinutes,
          'bufferMinutes': _bufferMinutes,
          'weeklySlots': availability,
        },
      ); }

      if (!mutOn(10536)) { ref.invalidate(availabilitySlotsProvider); }
      if ((mutOn(10537) ? (!(mounted)) : (mounted))) if (!mutOn(10538)) { Navigator.of(context).pop(); }
    } catch (e) {
      if ((mutOn(10539) ? (!(mounted)) : (mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(10540)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(10541) ? (!(mounted)) : (mounted))) if (!mutOn(10542)) { setState(() => _isSaving = (mutOn(10543) ? (true) : (false))); }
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
