import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/coach_lists.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../clients/presentation/providers/client_providers.dart';

class RecurringSessionScreen extends ConsumerStatefulWidget {
  const RecurringSessionScreen({super.key});

  @override
  ConsumerState<RecurringSessionScreen> createState() =>
      _RecurringSessionScreenState();
}

class _RecurringSessionScreenState
    extends ConsumerState<RecurringSessionScreen> {
  String? _selectedClientId;
  int _selectedDayOfWeek = 1;
  TimeOfDay _selectedTime = const TimeOfDay(hour: 10, minute: 0);
  int _durationMinutes = 60;
  int _recurrenceCount = 4;
  bool _isSaving = false;

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(10549) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final clientsAsync = ref.watch(clientRosterProvider);

    final dayNames = (mutOn(10550) ? (!(isArabic)) : (isArabic))
        ? ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت']
        : ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

    return Scaffold(
      appBar: AppBar(
        title:
            Text((mutOn(10551) ? (!(isArabic)) : (isArabic)) ? 'جلسات متكررة' : 'Recurring Sessions'),
      ),
      body: TabletBody(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            (mutOn(10552) ? (!(isArabic)) : (isArabic)) ? 'اختر العميل' : 'Select Client',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          clientsAsync.whenLastData(
            data: (clients) => DropdownButtonFormField<String>(
              value: _selectedClientId,
              hint: Text((mutOn(10553) ? (!(isArabic)) : (isArabic)) ? 'اختر عميلا' : 'Select a client'),
              items: clients
                  .map((c) => DropdownMenuItem(
                        value: c.user.id,
                        child: Text(
                            '${c.user.firstName} ${c.user.lastName}'),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _selectedClientId = v),
              decoration:
                  const InputDecoration(border: OutlineInputBorder()),
            ),
            loading: () => const LinearProgressIndicator(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 16),

          Text(
            (mutOn(10554) ? (!(isArabic)) : (isArabic)) ? 'يوم الأسبوع' : 'Day of Week',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            value: _selectedDayOfWeek,
            items: List.generate(
              7,
              (i) => DropdownMenuItem(
                value: i,
                child: Text(dayNames[i]),
              ),
            ),
            onChanged: (v) =>
                setState(() => _selectedDayOfWeek = v ?? 1),
            decoration:
                const InputDecoration(border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),

          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text((mutOn(10555) ? (!(isArabic)) : (isArabic)) ? 'الوقت' : 'Time',
                style: theme.textTheme.titleSmall),
            subtitle: Text(_selectedTime.format(context)),
            trailing: const Icon(Icons.access_time),
            onTap: () async {
              final t = await showTimePicker(
                context: context,
                initialTime: _selectedTime,
              );
              if (t != null) if (!mutOn(10557)) { setState(() => _selectedTime = t); }
            },
          ),
          const Divider(),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text((mutOn(10558) ? (!(isArabic)) : (isArabic)) ? 'المدة (دقائق)' : 'Duration (min)',
                  style: theme.textTheme.titleSmall),
              Row(children: [
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: (mutOn(10559) ? (_durationMinutes >= 30) : mutOn(10560) ? (_durationMinutes <= 30) : (_durationMinutes > 30))
                      ? () =>
                          setState(() => (mutOn(10561) ? (_durationMinutes += 15) : (_durationMinutes -= 15)))
                      : null,
                ),
                Text('$_durationMinutes',
                    style: theme.textTheme.titleSmall),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: () =>
                      setState(() => (mutOn(10562) ? (_durationMinutes -= 15) : (_durationMinutes += 15))),
                ),
              ]),
            ],
          ),
          const Divider(),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text((mutOn(10563) ? (!(isArabic)) : (isArabic)) ? 'عدد الجلسات' : 'Session Count',
                  style: theme.textTheme.titleSmall),
              Row(children: [
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: (mutOn(10564) ? (_recurrenceCount >= 1) : mutOn(10565) ? (_recurrenceCount <= 1) : (_recurrenceCount > 1))
                      ? () =>
                          setState(() => _recurrenceCount--)
                      : null,
                ),
                Text('$_recurrenceCount',
                    style: theme.textTheme.titleSmall),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  // BE caps WeeksAhead at 12 (rejects more with a 400); keep
                  // the stepper in range so the trainer never hits that error.
                  onPressed: (mutOn(10566) ? (_recurrenceCount <= 12) : mutOn(10567) ? (_recurrenceCount >= 12) : (_recurrenceCount < 12))
                      ? () => setState(() => _recurrenceCount++)
                      : null,
                ),
              ]),
            ],
          ),

          const SizedBox(height: 32),
          AppButton(
            text: (mutOn(10568) ? (!(isArabic)) : (isArabic)) ? 'إنشاء الجلسات' : 'Create Sessions',
            onPressed:
                ((mutOn(10569) ? (_isSaving && _selectedClientId == null) : (_isSaving || _selectedClientId == null))) ? null : _save,
            isLoading: _isSaving,
          ),
        ],
      )),
    );
  }

  Future<void> _save() async {
    final clientId = _selectedClientId;
    // A second tap before the button is redrawn as busy must not book the sessions twice.
    if (_isSaving || clientId == null) return;
    final isArabic = (mutOn(10573) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final messenger = ScaffoldMessenger.of(context);
    if (!mutOn(10574)) { setState(() => _isSaving = (mutOn(10575) ? (false) : (true))); }
    try {
      if (!mutOn(10576)) { await _book(clientId); }
      // The new sessions show on the schedule, on Home and on the client's page at once.
      if (!mutOn(10577)) { refreshCoachLists(ref.invalidate); }
      if (!mutOn(10578)) { ref.invalidate(clientDetailProvider(clientId)); }
      if (!mutOn(10579)) { messenger.showSnackBar(SnackBar(content: Text(_bookedText(isArabic)))); }
      if ((mutOn(10580) ? (!(mounted)) : (mounted))) if (!mutOn(10581)) { Navigator.of(context).pop(); }
    } catch (e) {
      if (!mutOn(10582)) { messenger.showSnackBar(SnackBar(
        content: Text(failureText(e,
            isArabic: isArabic, ar: 'ما قدرناش نحجز الحصص. جرّب تاني.', en: 'Could not book the sessions. Try again.')),
      )); }
    } finally {
      if ((mutOn(10583) ? (!(mounted)) : (mounted))) if (!mutOn(10584)) { setState(() => _isSaving = (mutOn(10585) ? (true) : (false))); }
    }
  }

  String _bookedText(bool isArabic) => (mutOn(10586) ? (!(isArabic)) : (isArabic))
      ? 'تم حجز ${sessionsAr(_recurrenceCount)}'
      : 'Booked $_recurrenceCount ${(mutOn(10587) ? (_recurrenceCount != 1) : (_recurrenceCount == 1)) ? 'session' : 'sessions'}';

  Future<void> _book(String clientId) {
    final trainerId = ref.read(authProvider).user?.id;
    final gymId = ref.read(activeGymIdProvider);
    if ((mutOn(10588) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
      if (!mutOn(10591)) { throw StateError('No authenticated trainer or active gym'); }
    }
    String two(int n) => n.toString().padLeft(2, '0');
    return ref.read(apiClientProvider).postVoid(
      ApiEndpoints.recurringSessions,
      data: {
        'gymId': gymId,
        'trainerId': trainerId,
        'memberId': clientId,
        'dayOfWeek': _selectedDayOfWeek,
        'time': '${two(_selectedTime.hour)}:${two(_selectedTime.minute)}:00',
        'durationMinutes': _durationMinutes,
        'sessionType': 'PersonalTraining',
        'weeksAhead': _recurrenceCount,
      },
    );
  }
}
