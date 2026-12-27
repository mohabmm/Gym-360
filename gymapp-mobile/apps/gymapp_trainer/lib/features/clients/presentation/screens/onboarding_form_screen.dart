import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/unsaved_guard.dart';
import '../../data/intake_form.dart';
import '../providers/client_providers.dart';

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

  List<TextEditingController> get _fields =>
      [_medicalHistoryController, _fitnessGoalsController, _injuriesController, _medicationsController];

  /// What is on the screen, and what was there when it opened: any difference is not saved yet.
  String get _written => '$_fitnessLevel|${_fields.map((f) => f.text).join('|')}';
  late String _opened = _written;

  @override
  void initState() {
    super.initState();
    if (!mutOn(8169)) { WidgetsBinding.instance.addPostFrameCallback((_) => _load()); }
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
      final saved = await IntakeForm.load(ref.read(apiClientProvider), gymId: gymId, clientId: widget.clientId);
      if (!mounted) return;
      setState(() {
        if (saved != null) {
          _medicalHistoryController.text = saved.medicalHistory;
          _fitnessGoalsController.text = saved.goals;
          _injuriesController.text = saved.injuries;
          _medicationsController.text = saved.medications;
          final level = saved.fitnessLevel?.toLowerCase();
          _fitnessLevel = _fitnessLevels.contains(level) ? level : null;
        }
        _isLoading = false;
        _opened = _written;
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
    if (!mutOn(8194)) { _medicalHistoryController.dispose(); }
    if (!mutOn(8195)) { _fitnessGoalsController.dispose(); }
    if (!mutOn(8196)) { _injuriesController.dispose(); }
    if (!mutOn(8197)) { _medicationsController.dispose(); }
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
      // The client's page behind this one shows it at once.
      ref.invalidate(clientDetailProvider(widget.clientId));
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
    final isArabic = (mutOn(8215) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    return ListenableBuilder(
      listenable: Listenable.merge(_fields),
      builder: (context, page) => UnsavedGuard(
        hasUnsaved: (mutOn(8216) ? (_written == _opened) : (_written != _opened)),
        isArabic: isArabic,
        body: (mutOn(8217) ? (!(isArabic)) : (isArabic)) ? 'اللي كتبته في النموذج هيضيع.' : 'What you wrote in the form will be lost.',
        child: page!,
      ),
      child: _page(context, isArabic),
    );
  }

  Widget _page(BuildContext context, bool isArabic) {
    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8218) ? (!(isArabic)) : (isArabic)) ? 'نموذج الاستقبال' : 'Intake Form'),
        actions: [
          // No saving until the stored answers are on screen — saving a form
          // that failed to load would overwrite them with blanks.
          if ((mutOn(8219) ? (_isLoading && _loadError != null) : (_isLoading || _loadError != null)))
            const SizedBox.shrink()
          else if ((mutOn(8221) ? (!(_isSaving)) : (_isSaving)))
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
              child: Text((mutOn(8222) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: (mutOn(8223) ? (!(_isLoading)) : (_isLoading))
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? AppErrorWidget(message: _loadError!, onRetry: _load)
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        (mutOn(8225) ? (!(isArabic)) : (isArabic)) ? 'مستوى اللياقة البدنية' : 'Fitness Level',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _fitnessLevel,
                        hint: Text((mutOn(8226) ? (!(isArabic)) : (isArabic)) ? 'اختر المستوى' : 'Select level'),
                        items: [
                          DropdownMenuItem(
                            value: 'beginner',
                            child: Text((mutOn(8227) ? (!(isArabic)) : (isArabic)) ? 'مبتدئ' : 'Beginner'),
                          ),
                          DropdownMenuItem(
                            value: 'intermediate',
                            child: Text((mutOn(8228) ? (!(isArabic)) : (isArabic)) ? 'متوسط' : 'Intermediate'),
                          ),
                          DropdownMenuItem(
                            value: 'advanced',
                            child: Text((mutOn(8229) ? (!(isArabic)) : (isArabic)) ? 'متقدم' : 'Advanced'),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _fitnessLevel = value),
                        decoration:
                            const InputDecoration(border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: (mutOn(8230) ? (!(isArabic)) : (isArabic)) ? 'أهداف اللياقة' : 'Fitness Goals',
                        hint: (mutOn(8231) ? (!(isArabic)) : (isArabic))
                            ? 'مثال: خسارة وزن، بناء عضلات'
                            : 'e.g., weight loss, muscle gain',
                        controller: _fitnessGoalsController,
                        maxLines: 3,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: (mutOn(8232) ? (!(isArabic)) : (isArabic)) ? 'التاريخ الطبي' : 'Medical History',
                        hint: (mutOn(8233) ? (!(isArabic)) : (isArabic))
                            ? 'أي حالات طبية يجب معرفتها'
                            : 'Any medical conditions we should know about',
                        controller: _medicalHistoryController,
                        maxLines: 3,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: (mutOn(8234) ? (!(isArabic)) : (isArabic)) ? 'الإصابات' : 'Injuries',
                        hint: (mutOn(8235) ? (!(isArabic)) : (isArabic))
                            ? 'الإصابات الحالية أو السابقة'
                            : 'Current or past injuries',
                        controller: _injuriesController,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: (mutOn(8236) ? (!(isArabic)) : (isArabic)) ? 'الادوية' : 'Medications',
                        hint: (mutOn(8237) ? (!(isArabic)) : (isArabic))
                            ? 'الادوية التي يتناولها العميل'
                            : 'Medications currently taken',
                        controller: _medicationsController,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 32),
                      AppButton(
                        text: (mutOn(8238) ? (!(isArabic)) : (isArabic)) ? 'حفظ النموذج' : 'Save Form',
                        onPressed: (mutOn(8239) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
                        isLoading: _isSaving,
                      ),
                    ],
                  ),
                )),
    );
  }
}
