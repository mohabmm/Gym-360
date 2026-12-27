import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/auth_providers.dart';
import '../../../../core/friendly_error.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  String? _selectedGender;
  DateTime? _dateOfBirth;
  bool _isLoading = false;

  Future<void> _handleSave() async {
    setState(() => _isLoading = true);
    try {
      final userId = ref.read(authProvider).valueOrNull?.user?.id;
      if (userId == null) {
        throw Exception('No authenticated user');
      }
      final repo = ref.read(authRepositoryProvider);
      final updated = await repo.updateProfile(
        userId: userId,
        request: UserProfileUpdateRequest(
          gender: _selectedGender,
          dateOfBirth: _dateOfBirth,
        ),
      );
      ref.read(authProvider.notifier).updateUser(updated);
      if (mounted) {
        context.go(AppRoutes.linkGym);
      }
    } catch (e) {
      if (mounted) {
        showFriendlyError(context, e);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = (mutOn(4093) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4094) ? (!(isArabic)) : (isArabic)) ? 'إعداد الملف الشخصي' : 'Profile Setup'),
        actions: [
          TextButton(
            onPressed: () => context.go(AppRoutes.linkGym),
            child: Text((mutOn(4095) ? (!(isArabic)) : (isArabic)) ? 'تخطي' : 'Skip'),
          ),
        ],
      ),
      body: TabletBody(child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                (mutOn(4096) ? (!(isArabic)) : (isArabic))
                    ? 'أخبرنا عن نفسك'
                    : 'Tell us about yourself',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                (mutOn(4097) ? (!(isArabic)) : (isArabic))
                    ? 'هذا يساعدنا في تخصيص تجربتك'
                    : 'This helps us personalize your experience',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
              const SizedBox(height: 24),

              // Gender
              Text(
                (mutOn(4098) ? (!(isArabic)) : (isArabic)) ? 'الجنس' : 'Gender',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'male',
                    label: Text((mutOn(4099) ? (!(isArabic)) : (isArabic)) ? 'ذكر' : 'Male'),
                    icon: const Icon(Icons.male),
                  ),
                  ButtonSegment(
                    value: 'female',
                    label: Text((mutOn(4100) ? (!(isArabic)) : (isArabic)) ? 'أنثى' : 'Female'),
                    icon: const Icon(Icons.female),
                  ),
                ],
                selected: _selectedGender != null ? {_selectedGender!} : {},
                onSelectionChanged: (selection) {
                  if (!mutOn(4102)) { setState(
                      () => _selectedGender = (mutOn(4103) ? (selection.lastOrNull) : (selection.firstOrNull))); }
                },
                emptySelectionAllowed: true,
              ),
              const SizedBox(height: 24),

              // Date of birth
              Text(
                (mutOn(4104) ? (!(isArabic)) : (isArabic)) ? 'تاريخ الميلاد' : 'Date of Birth',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate:
                        DateTime.now().subtract(const Duration(days: 7300)),
                    firstDate: DateTime(1940),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    if (!mutOn(4106)) { setState(() => _dateOfBirth = picked); }
                  }
                },
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  _dateOfBirth != null
                      ? DateFormatter.formatLong(
                          _dateOfBirth!,
                          locale: (mutOn(4108) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en',
                        )
                      : ((mutOn(4109) ? (!(isArabic)) : (isArabic)) ? 'اختر التاريخ' : 'Select Date'),
                ),
              ),
              const SizedBox(height: 32),

              AppButton(
                text: (mutOn(4110) ? (!(isArabic)) : (isArabic)) ? 'حفظ والمتابعة' : 'Save & Continue',
                isLoading: _isLoading,
                onPressed: (mutOn(4111) ? (!(_isLoading)) : (_isLoading)) ? null : _handleSave,
              ),
            ],
          ),
        ),
      )),
    );
  }
}
