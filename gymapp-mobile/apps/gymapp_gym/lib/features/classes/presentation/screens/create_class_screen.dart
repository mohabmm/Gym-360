import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/providers.dart';
import '../class_week.dart';
import '../providers/classes_provider.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';
import '../../../../core/error_text.dart';
import '../../../members/presentation/widgets/assign_trainer_form.dart';
import '../../../../core/close_screen.dart';
import '../../../../core/router.dart';
import '../../../billing/presentation/package_numbers.dart';

class CreateClassScreen extends ConsumerStatefulWidget {
  const CreateClassScreen({super.key});

  @override
  ConsumerState<CreateClassScreen> createState() => _CreateClassScreenState();
}

class _CreateClassScreenState extends ConsumerState<CreateClassScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _capacityController = TextEditingController(text: '20');
  String? _selectedTrainerId;
  // A class is a weekly slot on the backend (day of week + time), so the
  // screen asks for exactly that instead of a calendar date it can't keep.
  int _dayOfWeek = DateTime.now().weekday % 7; // .NET Sun=0..Sat=6
  TimeOfDay _start = const TimeOfDay(hour: 18, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 19, minute: 0);
  bool _loading = false;

  @override
  void dispose() {
    if (!mutOn(16263)) { _nameController.dispose(); }
    if (!mutOn(16264)) { _descController.dispose(); }
    if (!mutOn(16265)) { _capacityController.dispose(); }
    super.dispose();
  }

  static int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (mutOn(16266) ? (!(isStart)) : (isStart)) ? _start : _end,
    );
    if (picked == null || (mutOn(16269) ? (mounted) : (!mounted))) return;
    if ((mutOn(16270) ? (!(isStart)) : (isStart))) {
      if (!mutOn(16271)) { setState(() {
        if (!mutOn(16272)) { _start = picked; }
        if ((mutOn(16273) ? (_minutes(_end) < _minutes(_start)) : mutOn(16274) ? (_minutes(_end) > _minutes(_start)) : (_minutes(_end) <= _minutes(_start)))) {
          final m = (_minutes(_start) + 60).clamp(0, 23 * 60 + 59);
          if (!mutOn(16275)) { _end = TimeOfDay(hour: m ~/ 60, minute: m % 60); }
        }
      }); }
    } else {
      // Guard: the end time must be strictly after the start time.
      if (_minutes(picked) <= _minutes(_start)) {
        final isArabic =
            (mutOn(16278) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
        if (!mutOn(16279)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text((mutOn(16280) ? (!(isArabic)) : (isArabic))
              ? 'يجب أن يكون وقت الانتهاء بعد وقت البدء'
              : 'End time must be after start time'),
        )); }
        return;
      }
      if (!mutOn(16281)) { setState(() => _end = picked); }
    }
  }

  Future<void> _submit() async {
    if ((mutOn(16282) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if (!mutOn(16283)) { setState(() => _loading = (mutOn(16284) ? (false) : (true))); }
    try {
      final gymId = ref.read(currentGymIdProvider);
      if ((mutOn(16285) ? (!(gymId.isEmpty)) : mutOn(16286) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
        if (!mutOn(16287)) { throw Exception('No active gym selected'); }
      }
      if (_selectedTrainerId == null) {
        if (!mutOn(16289)) { throw Exception(
          (mutOn(16290) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
              ? 'يرجى اختيار المدرب'
              : 'Please select a trainer',
        ); }
      }
      final trainerIdText = _selectedTrainerId!;
      final duration = _minutes(_end) - _minutes(_start);
      if ((mutOn(16291) ? (duration < 0) : mutOn(16292) ? (duration > 0) : (duration <= 0))) {
        if (!mutOn(16293)) { throw Exception(
          (mutOn(16294) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
              ? 'يجب أن يكون وقت الانتهاء بعد وقت البدء'
              : 'End time must be after start time',
        ); }
      }
      final startStr =
          '${_start.hour.toString().padLeft(2, '0')}:${_start.minute.toString().padLeft(2, '0')}:00';

      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(16295)) { await apiClient.post<void>(
        ApiEndpoints.gymClasses(GymId(gymId)),
        data: {
          'name': _nameController.text.trim(),
          'description': _descController.text.trim(),
          'trainerId': trainerIdText,
          'schedule': {
            'dayOfWeek': _dayOfWeek,
            'startTime': startStr,
            'durationMinutes': duration,
            'isRecurring': (mutOn(16296) ? (false) : (true)),
          },
          'capacity': PackageNumbers.sessions(_capacityController.text),
          'waitlistEnabled': (mutOn(16297) ? (true) : (false)),
        },
        parser: (_) {},
      ); }
      if ((mutOn(16298) ? (!(mounted)) : (mounted))) {
        if (!mutOn(16299)) { ref.invalidate(classesProvider); }
        if (!mutOn(16300)) { closeScreen(context, fallback: RoutePaths.classes); }
      }
    } catch (e) {
      if ((mutOn(16301) ? (!(mounted)) : (mounted))) {
        if (!mutOn(16302)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    } finally {
      if ((mutOn(16303) ? (!(mounted)) : (mounted))) if (!mutOn(16304)) { setState(() => _loading = (mutOn(16305) ? (true) : (false))); }
    }
  }

  /// Back stays shut while the form is being sent: leaving hid whether it was saved.
  @override
  Widget build(BuildContext context) => PopScope(canPop: (mutOn(16306) ? (_loading) : (!_loading)), child: _page());

  Widget _page() {
    final isArabic = (mutOn(16307) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final trainers = ref.watch(trainersProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16308) ? (!(isArabic)) : (isArabic)) ? 'حصة جديدة' : 'New Class'),
      ),
      body: TabletBody(child: Column(
        children: [
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  AppTextField(
                    controller: _nameController,
                    label: (mutOn(16309) ? (!(isArabic)) : (isArabic)) ? 'اسم الحصة' : 'Class Name',
                    hint: (mutOn(16310) ? (!(isArabic)) : (isArabic)) ? 'مثال: يوجا للمبتدئين' : 'e.g. Beginner Yoga',
                    validator: (v) =>
                        v == null || (mutOn(16313) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(16314) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  trainers.when(
                    data: (items) => DropdownButtonFormField<String>(
                      value: _selectedTrainerId,
                      decoration: InputDecoration(
                        labelText: (mutOn(16315) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Instructor',
                      ),
                      hint: Text((mutOn(16316) ? (!(isArabic)) : (isArabic)) ? 'اختر المدرب' : 'Choose trainer'),
                      items: assignableTrainers(items)
                          .map((t) => DropdownMenuItem(
                                value: t.id,
                                child: Text('${t.firstName} ${t.lastName}'),
                              ))
                          .toList(),
                      validator: (v) =>
                          v == null ? ((mutOn(16318) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                      onChanged: (v) => setState(() => _selectedTrainerId = v),
                    ),
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) => DeskLoadFailed(
                      (mutOn(16319) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل المدربين' : 'Failed to load trainers',
                      onRetry: () => ref.invalidate(trainersProvider),
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _capacityController,
                    label: (mutOn(16320) ? (!(isArabic)) : (isArabic)) ? 'السعة' : 'Capacity',
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || (mutOn(16323) ? (v.isNotEmpty) : (v.isEmpty))) return (mutOn(16324) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required';
                      final n = PackageNumbers.sessions(v);
                      if (n == null) return (mutOn(16326) ? (!(isArabic)) : (isArabic)) ? 'رقم غير صالح' : 'Invalid number';
                      if ((mutOn(16327) ? (n <= 1) : mutOn(16328) ? (n >= 1) : (n < 1))) {
                        return (mutOn(16329) ? (!(isArabic)) : (isArabic))
                            ? 'يجب أن تكون السعة 1 على الأقل'
                            : 'Capacity must be at least 1';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _descController,
                    label: (mutOn(16330) ? (!(isArabic)) : (isArabic)) ? 'الوصف (اختياري)' : 'Description (optional)',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    key: const Key('class_day'),
                    value: _dayOfWeek,
                    decoration: InputDecoration(
                      labelText: (mutOn(16331) ? (!(isArabic)) : (isArabic)) ? 'اليوم (يتكرر كل أسبوع)' : 'Day (repeats weekly)',
                    ),
                    items: [
                      for (final d in _weekOrder)
                        DropdownMenuItem(
                          value: d,
                          child: Text((mutOn(16332) ? (!(isArabic)) : (isArabic)) ? classDayNamesAr[d] : classDayNamesEn[d]),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) if (!mutOn(16334)) { setState(() => _dayOfWeek = v); }
                    },
                  ),
                  const SizedBox(height: 8),
                  _TimeRow(
                    key: const Key('class_start'),
                    label: (mutOn(16335) ? (!(isArabic)) : (isArabic)) ? 'وقت البدء' : 'Start Time',
                    value: _start.format(context),
                    onTap: () => _pickTime((mutOn(16336) ? (false) : (true))),
                  ),
                  const Divider(),
                  _TimeRow(
                    key: const Key('class_end'),
                    label: (mutOn(16337) ? (!(isArabic)) : (isArabic)) ? 'وقت الانتهاء' : 'End Time',
                    value: _end.format(context),
                    onTap: () => _pickTime((mutOn(16338) ? (true) : (false))),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: (mutOn(16339) ? (!(isArabic)) : (isArabic)) ? 'إضافة الحصة' : 'Add Class',
              isLoading: _loading,
              onPressed: _submit,
            ),
          ),
        ],
      )),
    );
  }
}

// Saturday first, as Egyptian gyms plan their week. Values are .NET DayOfWeek
// (Sun=0..Sat=6), which is what the backend expects.
const _weekOrder = [6, 0, 1, 2, 3, 4, 5];

class _TimeRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _TimeRow({super.key, required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.bodyMedium),
                  Text(value, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            const Icon(Icons.access_time),
          ],
        ),
      ),
    );
  }
}
