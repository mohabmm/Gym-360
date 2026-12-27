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
    if (!mutOn(15832)) { _nameController.dispose(); }
    if (!mutOn(15833)) { _descController.dispose(); }
    if (!mutOn(15834)) { _capacityController.dispose(); }
    super.dispose();
  }

  static int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (mutOn(15835) ? (!(isStart)) : (isStart)) ? _start : _end,
    );
    if (picked == null || (mutOn(15838) ? (mounted) : (!mounted))) return;
    if ((mutOn(15839) ? (!(isStart)) : (isStart))) {
      if (!mutOn(15840)) { setState(() {
        if (!mutOn(15841)) { _start = picked; }
        if ((mutOn(15842) ? (_minutes(_end) < _minutes(_start)) : mutOn(15843) ? (_minutes(_end) > _minutes(_start)) : (_minutes(_end) <= _minutes(_start)))) {
          final m = (_minutes(_start) + 60).clamp(0, 23 * 60 + 59);
          if (!mutOn(15844)) { _end = TimeOfDay(hour: m ~/ 60, minute: m % 60); }
        }
      }); }
    } else {
      // Guard: the end time must be strictly after the start time.
      if (_minutes(picked) <= _minutes(_start)) {
        final isArabic =
            (mutOn(15847) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
        if (!mutOn(15848)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text((mutOn(15849) ? (!(isArabic)) : (isArabic))
              ? 'يجب أن يكون وقت الانتهاء بعد وقت البدء'
              : 'End time must be after start time'),
        )); }
        return;
      }
      if (!mutOn(15850)) { setState(() => _end = picked); }
    }
  }

  Future<void> _submit() async {
    if ((mutOn(15851) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if (!mutOn(15852)) { setState(() => _loading = (mutOn(15853) ? (false) : (true))); }
    try {
      final gymId = ref.read(currentGymIdProvider);
      if ((mutOn(15854) ? (!(gymId.isEmpty)) : mutOn(15855) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
        if (!mutOn(15856)) { throw Exception('No active gym selected'); }
      }
      if (_selectedTrainerId == null) {
        if (!mutOn(15858)) { throw Exception(
          (mutOn(15859) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
              ? 'يرجى اختيار المدرب'
              : 'Please select a trainer',
        ); }
      }
      final trainerIdText = _selectedTrainerId!;
      final duration = _minutes(_end) - _minutes(_start);
      if ((mutOn(15860) ? (duration < 0) : mutOn(15861) ? (duration > 0) : (duration <= 0))) {
        if (!mutOn(15862)) { throw Exception(
          (mutOn(15863) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
              ? 'يجب أن يكون وقت الانتهاء بعد وقت البدء'
              : 'End time must be after start time',
        ); }
      }
      final startStr =
          '${_start.hour.toString().padLeft(2, '0')}:${_start.minute.toString().padLeft(2, '0')}:00';

      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(15864)) { await apiClient.post<void>(
        ApiEndpoints.gymClasses(GymId(gymId)),
        data: {
          'name': _nameController.text.trim(),
          'description': _descController.text.trim(),
          'trainerId': trainerIdText,
          'schedule': {
            'dayOfWeek': _dayOfWeek,
            'startTime': startStr,
            'durationMinutes': duration,
            'isRecurring': (mutOn(15865) ? (false) : (true)),
          },
          'capacity': PackageNumbers.sessions(_capacityController.text),
          'waitlistEnabled': (mutOn(15866) ? (true) : (false)),
        },
        parser: (_) {},
      ); }
      if ((mutOn(15867) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15868)) { ref.invalidate(classesProvider); }
        if (!mutOn(15869)) { closeScreen(context, fallback: RoutePaths.classes); }
      }
    } catch (e) {
      if ((mutOn(15870) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15871)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    } finally {
      if ((mutOn(15872) ? (!(mounted)) : (mounted))) if (!mutOn(15873)) { setState(() => _loading = (mutOn(15874) ? (true) : (false))); }
    }
  }

  /// Back stays shut while the form is being sent: leaving hid whether it was saved.
  @override
  Widget build(BuildContext context) => PopScope(canPop: (mutOn(15875) ? (_loading) : (!_loading)), child: _page());

  Widget _page() {
    final isArabic = (mutOn(15876) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final trainers = ref.watch(trainersProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15877) ? (!(isArabic)) : (isArabic)) ? 'حصة جديدة' : 'New Class'),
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
                    label: (mutOn(15878) ? (!(isArabic)) : (isArabic)) ? 'اسم الحصة' : 'Class Name',
                    hint: (mutOn(15879) ? (!(isArabic)) : (isArabic)) ? 'مثال: يوجا للمبتدئين' : 'e.g. Beginner Yoga',
                    validator: (v) =>
                        v == null || (mutOn(15882) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(15883) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  trainers.when(
                    data: (items) => DropdownButtonFormField<String>(
                      value: _selectedTrainerId,
                      decoration: InputDecoration(
                        labelText: (mutOn(15884) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Instructor',
                      ),
                      hint: Text((mutOn(15885) ? (!(isArabic)) : (isArabic)) ? 'اختر المدرب' : 'Choose trainer'),
                      items: assignableTrainers(items)
                          .map((t) => DropdownMenuItem(
                                value: t.id,
                                child: Text('${t.firstName} ${t.lastName}'),
                              ))
                          .toList(),
                      validator: (v) =>
                          v == null ? ((mutOn(15887) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                      onChanged: (v) => setState(() => _selectedTrainerId = v),
                    ),
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) =>
                        Text((mutOn(15888) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل المدربين' : 'Failed to load trainers'),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _capacityController,
                    label: (mutOn(15889) ? (!(isArabic)) : (isArabic)) ? 'السعة' : 'Capacity',
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || (mutOn(15892) ? (v.isNotEmpty) : (v.isEmpty))) return (mutOn(15893) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required';
                      final n = PackageNumbers.sessions(v);
                      if (n == null) return (mutOn(15895) ? (!(isArabic)) : (isArabic)) ? 'رقم غير صالح' : 'Invalid number';
                      if ((mutOn(15896) ? (n <= 1) : mutOn(15897) ? (n >= 1) : (n < 1))) {
                        return (mutOn(15898) ? (!(isArabic)) : (isArabic))
                            ? 'يجب أن تكون السعة 1 على الأقل'
                            : 'Capacity must be at least 1';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _descController,
                    label: (mutOn(15899) ? (!(isArabic)) : (isArabic)) ? 'الوصف (اختياري)' : 'Description (optional)',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    key: const Key('class_day'),
                    value: _dayOfWeek,
                    decoration: InputDecoration(
                      labelText: (mutOn(15900) ? (!(isArabic)) : (isArabic)) ? 'اليوم (يتكرر كل أسبوع)' : 'Day (repeats weekly)',
                    ),
                    items: [
                      for (final d in _weekOrder)
                        DropdownMenuItem(
                          value: d,
                          child: Text((mutOn(15901) ? (!(isArabic)) : (isArabic)) ? _dayNamesAr[d] : _dayNamesEn[d]),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) if (!mutOn(15903)) { setState(() => _dayOfWeek = v); }
                    },
                  ),
                  const SizedBox(height: 8),
                  _TimeRow(
                    key: const Key('class_start'),
                    label: (mutOn(15904) ? (!(isArabic)) : (isArabic)) ? 'وقت البدء' : 'Start Time',
                    value: _start.format(context),
                    onTap: () => _pickTime((mutOn(15905) ? (false) : (true))),
                  ),
                  const Divider(),
                  _TimeRow(
                    key: const Key('class_end'),
                    label: (mutOn(15906) ? (!(isArabic)) : (isArabic)) ? 'وقت الانتهاء' : 'End Time',
                    value: _end.format(context),
                    onTap: () => _pickTime((mutOn(15907) ? (true) : (false))),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: (mutOn(15908) ? (!(isArabic)) : (isArabic)) ? 'إضافة الحصة' : 'Add Class',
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
