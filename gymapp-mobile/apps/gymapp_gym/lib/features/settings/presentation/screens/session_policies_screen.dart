import 'package:flutter/material.dart';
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
    _cancelWindowController.dispose();
    _noshowThresholdController.dispose();
    _noshowWindowDaysController.dispose();
    super.dispose();
  }

  void _initFrom(Map<String, dynamic> policies) {
    if (_initialized) return;
    _initialized = true;
    _cancelWindowController.text =
        (policies['cancellationWindowHours'] ?? 24).toString();
    _noshowThresholdController.text =
        (policies['noshowThreshold'] ?? 3).toString();
    _noshowWindowDaysController.text =
        (policies['noshowWindowDays'] ?? 30).toString();
    _noshowAction =
        (policies['noshowAction'] as String?) ?? 'FlagOnly';
  }

  Future<void> _save() async {
    final threshold = PackageNumbers.sessions(_noshowThresholdController.text);
    final windowDays = PackageNumbers.sessions(_noshowWindowDaysController.text);
    // The cancellation window has no backend validation, and a negative value
    // silently inverts the late-cancellation math (hoursUntilSession < window),
    // so guard it here: 0 (cancel anytime) .. 168h (one week).
    final cancelWindow = PackageNumbers.sessions(_cancelWindowController.text);
    if (threshold == null || threshold <= 0 ||
        windowDays == null || windowDays <= 0 ||
        cancelWindow == null || cancelWindow < 0 || cancelWindow > 168) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            Localizations.localeOf(context).languageCode == 'ar'
                ? 'أدخل قيم صحيحة'
                : 'Enter valid values',
          ),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);

      await apiClient.put<void>(
        ApiEndpoints.gymSessionPolicy(GymId(gymId)),
        data: {
          'cancellationWindowHours': cancelWindow,
          'noshowThreshold': threshold,
          'noshowWindowDays': windowDays,
          'noshowAction': _noshowAction,
        },
        parser: (_) {},
      );
      if (mounted) {
        ref.invalidate(gymSessionPoliciesProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              Localizations.localeOf(context).languageCode == 'ar'
                  ? 'تم حفظ السياسات'
                  : 'Policies saved',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final policies = ref.watch(gymSessionPoliciesProvider);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);

    final actionLabels = {
      'FlagOnly': isArabic ? 'تسجيل فقط' : 'Flag Only',
      'NotifyTrainer': isArabic ? 'إشعار المدرب' : 'Notify Trainer',
      'SuspendBooking': isArabic ? 'تعليق الحجز' : 'Suspend Booking',
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'سياسات الحصص' : 'Session Policies'),
      ),
      body: TabletBody(child: policies.when(
        data: (p) {
          _initFrom(p);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isArabic ? 'سياسة الالغاء' : 'Cancellation Policy',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isArabic
                          ? 'يمكن للأعضاء إلغاء الحصة قبل موعدها بـ:'
                          : 'Members can cancel sessions up to this long before the start:',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _cancelWindowController,
                      label: isArabic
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
                      isArabic ? 'سياسة الغياب' : 'No-Show Policy',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _noshowThresholdController,
                      label: isArabic
                          ? 'عدد مرات الغياب قبل الإجراء'
                          : 'No-Show Count Before Action',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _noshowWindowDaysController,
                      label: isArabic
                          ? 'فترة احتساب الغياب (أيام)'
                          : 'No-Show Window (days)',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isArabic ? 'إجراء الغياب' : 'No-Show Action',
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
                          selected: _noshowAction == action,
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
                text: isArabic ? 'حفظ السياسات' : 'Save Policies',
                isLoading: _saving,
                onPressed: _save,
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: isArabic ? 'خطأ في التحميل' : 'Error loading policies',
          onRetry: () => ref.invalidate(gymSessionPoliciesProvider),
        ),
      )),
    );
  }
}
