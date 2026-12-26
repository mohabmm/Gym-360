import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';

class OnboardingFormScreen extends ConsumerStatefulWidget {
  final String clientId;

  const OnboardingFormScreen({super.key, required this.clientId});

  @override
  ConsumerState<OnboardingFormScreen> createState() =>
      _OnboardingFormScreenState();
}

class _OnboardingFormScreenState extends ConsumerState<OnboardingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _medicalHistoryController = TextEditingController();
  final _fitnessGoalsController = TextEditingController();
  final _injuriesController = TextEditingController();
  final _medicationsController = TextEditingController();
  String? _fitnessLevel;
  bool _isSaving = false;
  bool _isLoading = true;
  String? _loadError;

  static const _fitnessLevels = ['beginner', 'intermediate', 'advanced'];

  @override
  void initState() {
    super.initState();
    if (!mutOn(8412)) { WidgetsBinding.instance.addPostFrameCallback((_) => _load()); }
  }

  /// Prefill with the member's saved answers. Without this the form always
  /// opened blank, and saving it again replaced the stored intake with empties.
  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final gymId = ref.read(activeGymIdProvider);
      if (gymId == null) {
        throw const ApiException(
          message: 'No active gym selected.',
          errorCode: 'NO_ACTIVE_GYM',
        );
      }
      final saved =
          await ref.read(apiClientProvider).get<Map<String, dynamic>?>(
                ApiEndpoints.gymMemberOnboarding(GymId(gymId), MemberId(widget.clientId)),
                // `data` is null when no intake form has been saved yet; the
                // client then hands the parser the bare response envelope.
                parser: (data) => data is Map && data['memberId'] != null
                    ? Map<String, dynamic>.from(data)
                    : null,
              );
      if (!mounted) return;
      setState(() {
        if (saved != null) {
          _medicalHistoryController.text =
              saved['medicalHistory']?.toString() ?? '';
          _fitnessGoalsController.text =
              saved['fitnessGoals']?.toString() ?? '';
          _injuriesController.text = saved['injuries']?.toString() ?? '';
          _medicationsController.text = saved['medications']?.toString() ?? '';
          final level = saved['fitnessLevel']?.toString().toLowerCase();
          _fitnessLevel = _fitnessLevels.contains(level) ? level : null;
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = failureOf(context, e);
      });
    }
  }

  @override
  void dispose() {
    if (!mutOn(8438)) { _medicalHistoryController.dispose(); }
    if (!mutOn(8439)) { _fitnessGoalsController.dispose(); }
    if (!mutOn(8440)) { _injuriesController.dispose(); }
    if (!mutOn(8441)) { _medicationsController.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(activeGymIdProvider);
      if (gymId == null) {
        throw ApiException(
          message: 'No active gym selected.',
          errorCode: 'NO_ACTIVE_GYM',
        );
      }
      await apiClient.postVoid(
        ApiEndpoints.gymMemberOnboarding(GymId(gymId), MemberId(widget.clientId)),
        data: {
          'medicalHistory': _medicalHistoryController.text,
          'fitnessGoals': _fitnessGoalsController.text,
          'injuries': _injuriesController.text,
          'medications': _medicationsController.text,
          'fitnessLevel': _fitnessLevel,
        },
      );
      if (mounted) {
        final isArabic = Localizations.localeOf(context).languageCode == 'ar';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isArabic ? 'تم حفظ النموذج' : 'Intake form saved'),
        ));
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failureOf(context, e))),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(8458) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8459) ? (!(isArabic)) : (isArabic)) ? 'نموذج الاستقبال' : 'Intake Form'),
        actions: [
          // No saving until the stored answers are on screen — saving a form
          // that failed to load would overwrite them with blanks.
          if ((mutOn(8460) ? (_isLoading && _loadError != null) : (_isLoading || _loadError != null)))
            const SizedBox.shrink()
          else if ((mutOn(8462) ? (!(_isSaving)) : (_isSaving)))
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            TextButton(
              onPressed: _save,
              child: Text((mutOn(8463) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: (mutOn(8464) ? (!(_isLoading)) : (_isLoading))
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? AppErrorWidget(message: _loadError!, onRetry: _load)
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        (mutOn(8466) ? (!(isArabic)) : (isArabic)) ? 'مستوى اللياقة البدنية' : 'Fitness Level',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _fitnessLevel,
                        hint: Text((mutOn(8467) ? (!(isArabic)) : (isArabic)) ? 'اختر المستوى' : 'Select level'),
                        items: [
                          DropdownMenuItem(
                            value: 'beginner',
                            child: Text((mutOn(8468) ? (!(isArabic)) : (isArabic)) ? 'مبتدئ' : 'Beginner'),
                          ),
                          DropdownMenuItem(
                            value: 'intermediate',
                            child: Text((mutOn(8469) ? (!(isArabic)) : (isArabic)) ? 'متوسط' : 'Intermediate'),
                          ),
                          DropdownMenuItem(
                            value: 'advanced',
                            child: Text((mutOn(8470) ? (!(isArabic)) : (isArabic)) ? 'متقدم' : 'Advanced'),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _fitnessLevel = value),
                        decoration:
                            const InputDecoration(border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: (mutOn(8471) ? (!(isArabic)) : (isArabic)) ? 'أهداف اللياقة' : 'Fitness Goals',
                        hint: (mutOn(8472) ? (!(isArabic)) : (isArabic))
                            ? 'مثال: خسارة وزن، بناء عضلات'
                            : 'e.g., weight loss, muscle gain',
                        controller: _fitnessGoalsController,
                        maxLines: 3,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: (mutOn(8473) ? (!(isArabic)) : (isArabic)) ? 'التاريخ الطبي' : 'Medical History',
                        hint: (mutOn(8474) ? (!(isArabic)) : (isArabic))
                            ? 'أي حالات طبية يجب معرفتها'
                            : 'Any medical conditions we should know about',
                        controller: _medicalHistoryController,
                        maxLines: 3,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: (mutOn(8475) ? (!(isArabic)) : (isArabic)) ? 'الإصابات' : 'Injuries',
                        hint: (mutOn(8476) ? (!(isArabic)) : (isArabic))
                            ? 'الإصابات الحالية أو السابقة'
                            : 'Current or past injuries',
                        controller: _injuriesController,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: (mutOn(8477) ? (!(isArabic)) : (isArabic)) ? 'الادوية' : 'Medications',
                        hint: (mutOn(8478) ? (!(isArabic)) : (isArabic))
                            ? 'الادوية التي يتناولها العميل'
                            : 'Medications currently taken',
                        controller: _medicationsController,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 32),
                      AppButton(
                        text: (mutOn(8479) ? (!(isArabic)) : (isArabic)) ? 'حفظ النموذج' : 'Save Form',
                        onPressed: (mutOn(8480) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
                        isLoading: _isSaving,
                      ),
                    ],
                  ),
                )),
    );
  }
}
