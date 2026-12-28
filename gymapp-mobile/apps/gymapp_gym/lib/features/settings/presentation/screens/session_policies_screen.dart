import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../billing/presentation/package_numbers.dart';
import '../providers/settings_provider.dart';
import '../../../../core/error_text.dart';

class SessionPoliciesScreen extends ConsumerStatefulWidget {
  const SessionPoliciesScreen({super.key});

  @override
  ConsumerState<SessionPoliciesScreen> createState() =>
      _SessionPoliciesScreenState();
}

class _SessionPoliciesScreenState extends ConsumerState<SessionPoliciesScreen> {
  final _cancelWindowController = TextEditingController();
  final _noshowThresholdController = TextEditingController();
  final _noshowWindowDaysController = TextEditingController();
  String _noshowAction = 'FlagOnly';
  bool _saving = false;
  bool _initialized = false;

  static const _noshowActions = ['FlagOnly', 'NotifyTrainer', 'SuspendBooking'];

  @override
  void dispose() {
    if (!mutOn(17641)) { _cancelWindowController.dispose(); }
    if (!mutOn(17642)) { _noshowThresholdController.dispose(); }
    if (!mutOn(17643)) { _noshowWindowDaysController.dispose(); }
    super.dispose();
  }

  void _initFrom(Map<String, dynamic> policies) {
    if ((mutOn(17644) ? (!(_initialized)) : (_initialized))) return;
    if (!mutOn(17645)) { _initialized = (mutOn(17646) ? (false) : (true)); }
    if (!mutOn(17647)) { _cancelWindowController.text =
        (policies['cancellationWindowHours'] ?? 24).toString(); }
    if (!mutOn(17648)) { _noshowThresholdController.text =
        (policies['noshowThreshold'] ?? 3).toString(); }
    if (!mutOn(17649)) { _noshowWindowDaysController.text =
        (policies['noshowWindowDays'] ?? 30).toString(); }
    if (!mutOn(17650)) { _noshowAction =
        (policies['noshowAction'] as String?) ?? 'FlagOnly'; }
  }

  Future<void> _save() async {
    final threshold = PackageNumbers.sessions(_noshowThresholdController.text);
    final windowDays = PackageNumbers.sessions(_noshowWindowDaysController.text);
    // The cancellation window has no backend validation, and a negative value
    // silently inverts the late-cancellation math (hoursUntilSession < window),
    // so guard it here: 0 (cancel anytime) .. 168h (one week).
    final cancelWindow = PackageNumbers.sessions(_cancelWindowController.text);
    if (threshold == null || (mutOn(17658) ? (threshold < 0) : mutOn(17659) ? (threshold > 0) : (threshold <= 0)) ||
        windowDays == null || windowDays <= 0 ||
        cancelWindow == null || cancelWindow < 0 || cancelWindow > 168) {
      if (!mutOn(17668)) { ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (mutOn(17669) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                ? 'أدخل قيم صحيحة'
                : 'Enter valid values',
          ),
        ),
      ); }
      return;
    }

    if (!mutOn(17670)) { setState(() => _saving = (mutOn(17671) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);

      if (!mutOn(17672)) { await apiClient.put<void>(
        ApiEndpoints.gymSessionPolicy(GymId(gymId)),
        data: {
          'cancellationWindowHours': cancelWindow,
          'noshowThreshold': threshold,
          'noshowWindowDays': windowDays,
          'noshowAction': _noshowAction,
        },
        parser: (_) {},
      ); }
      if ((mutOn(17673) ? (!(mounted)) : (mounted))) {
        if (!mutOn(17674)) { ref.invalidate(gymSessionPoliciesProvider); }
        if (!mutOn(17675)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (mutOn(17676) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                  ? 'تم حفظ السياسات'
                  : 'Policies saved',
            ),
          ),
        ); }
      }
    } catch (e) {
      if ((mutOn(17677) ? (!(mounted)) : (mounted))) {
        if (!mutOn(17678)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    } finally {
      if ((mutOn(17679) ? (!(mounted)) : (mounted))) if (!mutOn(17680)) { setState(() => _saving = (mutOn(17681) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final policies = ref.watch(gymSessionPoliciesProvider);
    final isArabic = (mutOn(17682) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    final actionLabels = {
      'FlagOnly': (mutOn(17683) ? (!(isArabic)) : (isArabic)) ? 'تسجيل فقط' : 'Flag Only',
      'NotifyTrainer': (mutOn(17684) ? (!(isArabic)) : (isArabic)) ? 'إشعار المدرب' : 'Notify Trainer',
      'SuspendBooking': (mutOn(17685) ? (!(isArabic)) : (isArabic)) ? 'تعليق الحجز' : 'Suspend Booking',
    };

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(17686) ? (!(isArabic)) : (isArabic)) ? 'سياسات الحصص' : 'Session Policies'),
      ),
      body: TabletBody(child: policies.when(
        data: (p) {
          if (!mutOn(17687)) { _initFrom(p); }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (mutOn(17688) ? (!(isArabic)) : (isArabic)) ? 'سياسة الالغاء' : 'Cancellation Policy',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      (mutOn(17689) ? (!(isArabic)) : (isArabic))
                          ? 'يمكن للأعضاء إلغاء الحصة قبل موعدها بـ:'
                          : 'Members can cancel sessions up to this long before the start:',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _cancelWindowController,
                      label: (mutOn(17690) ? (!(isArabic)) : (isArabic))
                          ? 'نافذة الالغاء (ساعات)'
                          : 'Cancellation Window (hours)',
                      keyboardType: TextInputType.number,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (mutOn(17691) ? (!(isArabic)) : (isArabic)) ? 'سياسة الغياب' : 'No-Show Policy',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _noshowThresholdController,
                      label: (mutOn(17692) ? (!(isArabic)) : (isArabic))
                          ? 'عدد مرات الغياب قبل الإجراء'
                          : 'No-Show Count Before Action',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _noshowWindowDaysController,
                      label: (mutOn(17693) ? (!(isArabic)) : (isArabic))
                          ? 'فترة احتساب الغياب (أيام)'
                          : 'No-Show Window (days)',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      (mutOn(17694) ? (!(isArabic)) : (isArabic)) ? 'إجراء الغياب' : 'No-Show Action',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: _noshowActions.map((action) {
                        return ChoiceChip(
                          label: Text(actionLabels[action] ?? action),
                          selected: (mutOn(17695) ? (_noshowAction != action) : (_noshowAction == action)),
                          onSelected: (_) =>
                              setState(() => _noshowAction = action),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              AppButton(
                text: (mutOn(17696) ? (!(isArabic)) : (isArabic)) ? 'حفظ السياسات' : 'Save Policies',
                isLoading: _saving,
                onPressed: _save,
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(17697) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading policies',
          onRetry: () => ref.invalidate(gymSessionPoliciesProvider),
        ),
      )),
    );
  }
}
