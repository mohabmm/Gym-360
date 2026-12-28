import 'package:flutter/material.dart';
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
    _nameController.dispose();
    _descController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  static int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
    );
    if (picked == null || !mounted) return;
    if (isStart) {
      setState(() {
        _start = picked;
        if (_minutes(_end) <= _minutes(_start)) {
          final m = (_minutes(_start) + 60).clamp(0, 23 * 60 + 59);
          _end = TimeOfDay(hour: m ~/ 60, minute: m % 60);
        }
      });
    } else {
      // Guard: the end time must be strictly after the start time.
      if (_minutes(picked) <= _minutes(_start)) {
        final isArabic =
            Localizations.localeOf(context).languageCode == 'ar';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isArabic
              ? 'يجب أن يكون وقت الانتهاء بعد وقت البدء'
              : 'End time must be after start time'),
        ));
        return;
      }
      setState(() => _end = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final gymId = ref.read(currentGymIdProvider);
      if (gymId.isEmpty) {
        throw Exception('No active gym selected');
      }
      if (_selectedTrainerId == null) {
        throw Exception(
          Localizations.localeOf(context).languageCode == 'ar'
              ? 'يرجى اختيار المدرب'
              : 'Please select a trainer',
        );
      }
      final trainerIdText = _selectedTrainerId!;
      final duration = _minutes(_end) - _minutes(_start);
      if (duration <= 0) {
        throw Exception(
          Localizations.localeOf(context).languageCode == 'ar'
              ? 'يجب أن يكون وقت الانتهاء بعد وقت البدء'
              : 'End time must be after start time',
        );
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
            'isRecurring': true,
          },
          'capacity': PackageNumbers.sessions(_capacityController.text),
          'waitlistEnabled': false,
        },
        parser: (_) {},
      );
      if (mounted) {
        ref.invalidate(classesProvider);
        closeScreen(context, fallback: RoutePaths.classes);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e))));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Back stays shut while the form is being sent: leaving hid whether it was saved.
  @override
  Widget build(BuildContext context) => PopScope(canPop: !_loading, child: _page());

  Widget _page() {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final trainers = ref.watch(trainersProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'حصة جديدة' : 'New Class'),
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
                    label: isArabic ? 'اسم الحصة' : 'Class Name',
                    hint: isArabic ? 'مثال: يوجا للمبتدئين' : 'e.g. Beginner Yoga',
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? (isArabic ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  trainers.when(
                    data: (items) => DropdownButtonFormField<String>(
                      value: _selectedTrainerId,
                      decoration: InputDecoration(
                        labelText: isArabic ? 'المدرب' : 'Instructor',
                      ),
                      hint: Text(isArabic ? 'اختر المدرب' : 'Choose trainer'),
                      items: assignableTrainers(items)
                          .map((t) => DropdownMenuItem(
                                value: t.id,
                                child: Text('${t.firstName} ${t.lastName}'),
                              ))
                          .toList(),
                      validator: (v) =>
                          v == null ? (isArabic ? 'مطلوب' : 'Required') : null,
                      onChanged: (v) => setState(() => _selectedTrainerId = v),
                    ),
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) =>
                        Text(isArabic ? 'تعذر تحميل المدربين' : 'Failed to load trainers'),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _capacityController,
                    label: isArabic ? 'السعة' : 'Capacity',
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || v.isEmpty) return isArabic ? 'مطلوب' : 'Required';
                      final n = PackageNumbers.sessions(v);
                      if (n == null) return isArabic ? 'رقم غير صالح' : 'Invalid number';
                      if (n < 1) {
                        return isArabic
                            ? 'يجب أن تكون السعة 1 على الأقل'
                            : 'Capacity must be at least 1';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _descController,
                    label: isArabic ? 'الوصف (اختياري)' : 'Description (optional)',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    key: const Key('class_day'),
                    value: _dayOfWeek,
                    decoration: InputDecoration(
                      labelText: isArabic ? 'اليوم (يتكرر كل أسبوع)' : 'Day (repeats weekly)',
                    ),
                    items: [
                      for (final d in _weekOrder)
                        DropdownMenuItem(
                          value: d,
                          child: Text(isArabic ? _dayNamesAr[d] : _dayNamesEn[d]),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _dayOfWeek = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  _TimeRow(
                    key: const Key('class_start'),
                    label: isArabic ? 'وقت البدء' : 'Start Time',
                    value: _start.format(context),
                    onTap: () => _pickTime(true),
                  ),
                  const Divider(),
                  _TimeRow(
                    key: const Key('class_end'),
                    label: isArabic ? 'وقت الانتهاء' : 'End Time',
                    value: _end.format(context),
                    onTap: () => _pickTime(false),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: isArabic ? 'إضافة الحصة' : 'Add Class',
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
