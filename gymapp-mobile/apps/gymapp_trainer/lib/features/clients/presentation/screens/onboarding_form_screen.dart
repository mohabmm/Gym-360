import 'package:flutter/material.dart';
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
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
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
    _medicalHistoryController.dispose();
    _fitnessGoalsController.dispose();
    _injuriesController.dispose();
    _medicationsController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validateInView()) return;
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
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return ListenableBuilder(
      listenable: Listenable.merge(_fields),
      builder: (context, page) => UnsavedGuard(
        hasUnsaved: _written != _opened,
        isArabic: isArabic,
        body: isArabic ? 'اللي كتبته في النموذج هيضيع.' : 'What you wrote in the form will be lost.',
        child: page!,
      ),
      child: _page(context, isArabic),
    );
  }

  Widget _page(BuildContext context, bool isArabic) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'نموذج الاستقبال' : 'Intake Form'),
        actions: [
          // No saving until the stored answers are on screen — saving a form
          // that failed to load would overwrite them with blanks.
          if (_isLoading || _loadError != null)
            const SizedBox.shrink()
          else if (_isSaving)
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
              child: Text(isArabic ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? AppErrorWidget(message: _loadError!, onRetry: _load)
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        isArabic ? 'مستوى اللياقة البدنية' : 'Fitness Level',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _fitnessLevel,
                        hint: Text(isArabic ? 'اختر المستوى' : 'Select level'),
                        items: [
                          DropdownMenuItem(
                            value: 'beginner',
                            child: Text(isArabic ? 'مبتدئ' : 'Beginner'),
                          ),
                          DropdownMenuItem(
                            value: 'intermediate',
                            child: Text(isArabic ? 'متوسط' : 'Intermediate'),
                          ),
                          DropdownMenuItem(
                            value: 'advanced',
                            child: Text(isArabic ? 'متقدم' : 'Advanced'),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _fitnessLevel = value),
                        decoration:
                            const InputDecoration(border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: isArabic ? 'أهداف اللياقة' : 'Fitness Goals',
                        hint: isArabic
                            ? 'مثال: خسارة وزن، بناء عضلات'
                            : 'e.g., weight loss, muscle gain',
                        controller: _fitnessGoalsController,
                        maxLines: 3,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: isArabic ? 'التاريخ الطبي' : 'Medical History',
                        hint: isArabic
                            ? 'أي حالات طبية يجب معرفتها'
                            : 'Any medical conditions we should know about',
                        controller: _medicalHistoryController,
                        maxLines: 3,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: isArabic ? 'الإصابات' : 'Injuries',
                        hint: isArabic
                            ? 'الإصابات الحالية أو السابقة'
                            : 'Current or past injuries',
                        controller: _injuriesController,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: isArabic ? 'الادوية' : 'Medications',
                        hint: isArabic
                            ? 'الادوية التي يتناولها العميل'
                            : 'Medications currently taken',
                        controller: _medicationsController,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 32),
                      AppButton(
                        text: isArabic ? 'حفظ النموذج' : 'Save Form',
                        onPressed: _isSaving ? null : _save,
                        isLoading: _isSaving,
                      ),
                    ],
                  ),
                )),
    );
  }
}
