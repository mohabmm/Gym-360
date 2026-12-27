import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../providers/classes_provider.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';
import '../../../../core/error_text.dart';
import '../../../members/presentation/widgets/assign_trainer_form.dart';
import '../../../../core/close_screen.dart';
import '../../../../core/router.dart';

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
    if (!mutOn(15467)) { _nameController.dispose(); }
    if (!mutOn(15468)) { _descController.dispose(); }
    if (!mutOn(15469)) { _capacityController.dispose(); }
    super.dispose();
  }

  static int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (mutOn(15470) ? (!(isStart)) : (isStart)) ? _start : _end,
    );
    if (picked == null || (mutOn(15473) ? (mounted) : (!mounted))) return;
    if ((mutOn(15474) ? (!(isStart)) : (isStart))) {
      if (!mutOn(15475)) { setState(() {
        if (!mutOn(15476)) { _start = picked; }
        if ((mutOn(15477) ? (_minutes(_end) < _minutes(_start)) : mutOn(15478) ? (_minutes(_end) > _minutes(_start)) : (_minutes(_end) <= _minutes(_start)))) {
          final m = (_minutes(_start) + 60).clamp(0, 23 * 60 + 59);
          if (!mutOn(15479)) { _end = TimeOfDay(hour: m ~/ 60, minute: m % 60); }
        }
      }); }
    } else {
      // Guard: the end time must be strictly after the start time.
      if (_minutes(picked) <= _minutes(_start)) {
        final isArabic =
            (mutOn(15482) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
        if (!mutOn(15483)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text((mutOn(15484) ? (!(isArabic)) : (isArabic))
              ? 'يجب أن يكون وقت الانتهاء بعد وقت البدء'
              : 'End time must be after start time'),
        )); }
        return;
      }
      if (!mutOn(15485)) { setState(() => _end = picked); }
    }
  }

  Future<void> _submit() async {
    if ((mutOn(15486) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if (!mutOn(15487)) { setState(() => _loading = (mutOn(15488) ? (false) : (true))); }
    try {
      final gymId = ref.read(currentGymIdProvider);
      if ((mutOn(15489) ? (!(gymId.isEmpty)) : mutOn(15490) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
        if (!mutOn(15491)) { throw Exception('No active gym selected'); }
      }
      if (_selectedTrainerId == null) {
        if (!mutOn(15493)) { throw Exception(
          (mutOn(15494) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
              ? 'يرجى اختيار المدرب'
              : 'Please select a trainer',
        ); }
      }
      final trainerIdText = _selectedTrainerId!;
      final duration = _minutes(_end) - _minutes(_start);
      if ((mutOn(15495) ? (duration < 0) : mutOn(15496) ? (duration > 0) : (duration <= 0))) {
        if (!mutOn(15497)) { throw Exception(
          (mutOn(15498) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
              ? 'يجب أن يكون وقت الانتهاء بعد وقت البدء'
              : 'End time must be after start time',
        ); }
      }
      final startStr =
          '${_start.hour.toString().padLeft(2, '0')}:${_start.minute.toString().padLeft(2, '0')}:00';

      final apiClient = ref.read(apiClientProvider);
      await apiClient.post<void>(
        ApiEndpoints.gymClasses(GymId(gymId)),
        data: {
          'name': _nameController.text.trim(),
          'description': _descController.text.trim(),
          'trainerId': trainerIdText,
          'schedule': {
            'dayOfWeek': _dayOfWeek,
            'startTime': startStr,
            'durationMinutes': duration,
            'isRecurring': (mutOn(15500) ? (false) : (true)),
          },
          'capacity': int.tryParse(_capacityController.text) ?? 20,
          'waitlistEnabled': (mutOn(15501) ? (true) : (false)),
        },
        parser: (_) {},
      );
      if ((mutOn(15502) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15503)) { ref.invalidate(classesProvider); }
        if (!mutOn(15504)) { closeScreen(context, fallback: RoutePaths.classes); }
      }
    } catch (e) {
      if ((mutOn(15505) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15506)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    } finally {
      if ((mutOn(15507) ? (!(mounted)) : (mounted))) if (!mutOn(15508)) { setState(() => _loading = (mutOn(15509) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(15510) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final trainers = ref.watch(trainersProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15511) ? (!(isArabic)) : (isArabic)) ? 'حصة جديدة' : 'New Class'),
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
                    label: (mutOn(15512) ? (!(isArabic)) : (isArabic)) ? 'اسم الحصة' : 'Class Name',
                    hint: (mutOn(15513) ? (!(isArabic)) : (isArabic)) ? 'مثال: يوجا للمبتدئين' : 'e.g. Beginner Yoga',
                    validator: (v) =>
                        v == null || (mutOn(15516) ? (v.isNotEmpty) : (v.isEmpty)) ? ((mutOn(15517) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  trainers.when(
                    data: (items) => DropdownButtonFormField<String>(
                      value: _selectedTrainerId,
                      decoration: InputDecoration(
                        labelText: (mutOn(15518) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Instructor',
                      ),
                      hint: Text((mutOn(15519) ? (!(isArabic)) : (isArabic)) ? 'اختر المدرب' : 'Choose trainer'),
                      items: assignableTrainers(items)
                          .map((t) => DropdownMenuItem(
                                value: t.id,
                                child: Text('${t.firstName} ${t.lastName}'),
                              ))
                          .toList(),
                      validator: (v) =>
                          v == null ? ((mutOn(15521) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                      onChanged: (v) => setState(() => _selectedTrainerId = v),
                    ),
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) =>
                        Text((mutOn(15522) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل المدربين' : 'Failed to load trainers'),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _capacityController,
                    label: (mutOn(15523) ? (!(isArabic)) : (isArabic)) ? 'السعة' : 'Capacity',
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || (mutOn(15526) ? (v.isNotEmpty) : (v.isEmpty))) return (mutOn(15527) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required';
                      final n = int.tryParse(v);
                      if (n == null) return (mutOn(15529) ? (!(isArabic)) : (isArabic)) ? 'رقم غير صالح' : 'Invalid number';
                      if ((mutOn(15530) ? (n <= 1) : mutOn(15531) ? (n >= 1) : (n < 1))) {
                        return (mutOn(15532) ? (!(isArabic)) : (isArabic))
                            ? 'يجب أن تكون السعة 1 على الأقل'
                            : 'Capacity must be at least 1';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _descController,
                    label: (mutOn(15533) ? (!(isArabic)) : (isArabic)) ? 'الوصف (اختياري)' : 'Description (optional)',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    key: const Key('class_day'),
                    value: _dayOfWeek,
                    decoration: InputDecoration(
                      labelText: (mutOn(15534) ? (!(isArabic)) : (isArabic)) ? 'اليوم (يتكرر كل أسبوع)' : 'Day (repeats weekly)',
                    ),
                    items: [
                      for (final d in _weekOrder)
                        DropdownMenuItem(
                          value: d,
                          child: Text((mutOn(15535) ? (!(isArabic)) : (isArabic)) ? _dayNamesAr[d] : _dayNamesEn[d]),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) if (!mutOn(15537)) { setState(() => _dayOfWeek = v); }
                    },
                  ),
                  const SizedBox(height: 8),
                  _TimeRow(
                    key: const Key('class_start'),
                    label: (mutOn(15538) ? (!(isArabic)) : (isArabic)) ? 'وقت البدء' : 'Start Time',
                    value: _start.format(context),
                    onTap: () => _pickTime((mutOn(15539) ? (false) : (true))),
                  ),
                  const Divider(),
                  _TimeRow(
                    key: const Key('class_end'),
                    label: (mutOn(15540) ? (!(isArabic)) : (isArabic)) ? 'وقت الانتهاء' : 'End Time',
                    value: _end.format(context),
                    onTap: () => _pickTime((mutOn(15541) ? (true) : (false))),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: (mutOn(15542) ? (!(isArabic)) : (isArabic)) ? 'إضافة الحصة' : 'Add Class',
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
const _dayNamesAr = ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
const _dayNamesEn = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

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
