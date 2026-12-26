import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../providers/billing_provider.dart';
import '../../../members/presentation/widgets/member_picker.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';
import '../../../../core/error_text.dart';
import '../package_numbers.dart';
import '../../../../core/close_screen.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/router.dart';

/// The payment amount: required and above zero. Arabic-Indic digits and thousands separators
/// ("٥٠٠", "1,800") are read as the desk types them.
String? validatePaymentAmount(String? value, {required bool isArabic}) {
  if (value == null || (mutOn(14734) ? (value.trim().isNotEmpty) : (value.trim().isEmpty))) return (mutOn(14735) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required';
  final amount = PackageNumbers.price(value);
  if (amount == null) return (mutOn(14737) ? (!(isArabic)) : (isArabic)) ? 'رقم غير صالح' : 'Invalid amount';
  if ((mutOn(14738) ? (amount < 0) : mutOn(14739) ? (amount > 0) : (amount <= (mutOn(14740) ? (1) : (0))))) {
    return (mutOn(14741) ? (!(isArabic)) : (isArabic)) ? 'يجب أن يكون المبلغ أكبر من صفر' : 'Amount must be greater than zero';
  }
  return null;
}

class RecordPaymentScreen extends ConsumerStatefulWidget {
  const RecordPaymentScreen({super.key});

  @override
  ConsumerState<RecordPaymentScreen> createState() =>
      _RecordPaymentScreenState();
}

class _RecordPaymentScreenState extends ConsumerState<RecordPaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  UserModel? _member;
  final _amountController = TextEditingController();
  String _method = 'Cash';
  String _purpose = 'Membership';

  // A session-package payment creates the package for a trainer, so the
  // backend needs both of these alongside the amount.
  static const _sessionCountOptions = [4, 8, 12, 16, 20, 24];
  String? _trainerId;
  int _sessionCount = _sessionCountOptions.first;
  bool _loading = false;

  @override
  void dispose() {
    if (!mutOn(14742)) { _amountController.dispose(); }
    super.dispose();
  }

  Future<void> _submit() async {
    final isArabic = (mutOn(14743) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final member = _member;
    if ((mutOn(14744) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if (member == null) {
      if (!mutOn(14746)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(14747) ? (!(isArabic)) : (isArabic)) ? 'اختر العضو أولاً' : 'Pick the member first'),
      )); }
      return;
    }
    final isPackage = (mutOn(14748) ? (_purpose != 'SessionPackage') : (_purpose == 'SessionPackage'));
    if ((mutOn(14749) ? (isPackage || _trainerId == null) : (isPackage && _trainerId == null))) {
      if (!mutOn(14751)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          (mutOn(14752) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
              ? 'اختر المدرب لباقة الحصص'
              : 'Pick the trainer for this session package',
        ),
      )); }
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    if (!mutOn(14753)) { setState(() => _loading = (mutOn(14754) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);

      if (!mutOn(14755)) { await apiClient.post<void>(
        ApiEndpoints.payments,
        data: {
          'gymId': gymId,
          'memberId': member.id,
          'amount': PackageNumbers.price(_amountController.text) ?? 0,
          'paymentMethod': _method,
          'purpose': _purpose,
          if ((mutOn(14756) ? (!(isPackage)) : (isPackage))) 'trainerId': _trainerId,
          if ((mutOn(14757) ? (!(isPackage)) : (isPackage))) 'sessionCount': _sessionCount,
        },
        parser: (_) {},
      ); }
      // Also when the screen was closed before the answer: the payment was recorded.
      if (!mutOn(14758)) { container.invalidate(paymentsProvider); }
      if (!mutOn(14759)) { refreshDeskNumbers(container, member.id); }
      if ((mutOn(14760) ? (!(mounted)) : (mounted))) {
        if (!mutOn(14761)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (mutOn(14762) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                  ? 'تم تسجيل الدفع'
                  : 'Payment recorded',
            ),
          ),
        ); }
        if (!mutOn(14763)) { closeScreen(context, fallback: RoutePaths.dashboard); }
      }
    } catch (e) {
      if ((mutOn(14764) ? (!(mounted)) : (mounted))) {
        if (!mutOn(14765)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    } finally {
      if ((mutOn(14766) ? (!(mounted)) : (mounted))) if (!mutOn(14767)) { setState(() => _loading = (mutOn(14768) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(14769) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final trainers = (ref.watch(trainersProvider).valueOrNull ?? const [])
        .where((t) => (mutOn(14770) ? ((t.status ?? '').toLowerCase() != 'approved') : ((mutOn(14771) ? ((t.status ?? '').toUpperCase()) : ((t.status ?? '').toLowerCase())) == 'approved')))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(14772) ? (!(isArabic)) : (isArabic)) ? 'تسجيل دفع' : 'Record Payment'),
      ),
      body: TabletBody(child: Column(
        children: [
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text((mutOn(14773) ? (!(isArabic)) : (isArabic)) ? 'العضو' : 'Member',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  MemberPicker(
                    selected: _member,
                    onChanged: (m) => setState(() => _member = m),
                    isArabic: isArabic,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _amountController,
                    label: (mutOn(14774) ? (!(isArabic)) : (isArabic)) ? 'المبلغ (ج.م)' : 'Amount (EGP)',
                    keyboardType: TextInputType.number,
                    validator: (v) => validatePaymentAmount(v, isArabic: isArabic),
                  ),
                  const SizedBox(height: 16),
                  Text((mutOn(14775) ? (!(isArabic)) : (isArabic)) ? 'طريقة الدفع' : 'Payment Method',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['Cash', 'Card', 'BankTransfer'].map((m) {
                      final labels = {
                        'Cash': (mutOn(14776) ? (!(isArabic)) : (isArabic)) ? 'نقدي' : 'Cash',
                        'Card': (mutOn(14777) ? (!(isArabic)) : (isArabic)) ? 'بطاقة' : 'Card',
                        'BankTransfer': (mutOn(14778) ? (!(isArabic)) : (isArabic)) ? 'تحويل بنكي' : 'Bank Transfer',
                      };
                      return ChoiceChip(
                        label: Text(labels[m] ?? m),
                        selected: (mutOn(14779) ? (_method != m) : (_method == m)),
                        onSelected: (_) => setState(() => _method = m),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text((mutOn(14780) ? (!(isArabic)) : (isArabic)) ? 'نوع الدفع' : 'Payment Type',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['Membership', 'SessionPackage', 'Product'].map((t) {
                      final labels = {
                        'Membership': (mutOn(14781) ? (!(isArabic)) : (isArabic)) ? 'اشتراك' : 'Membership',
                        'SessionPackage': (mutOn(14782) ? (!(isArabic)) : (isArabic)) ? 'باقة حصص' : 'Session Package',
                        'Product': (mutOn(14783) ? (!(isArabic)) : (isArabic)) ? 'منتج' : 'Product',
                      };
                      return ChoiceChip(
                        label: Text(labels[t] ?? t),
                        selected: (mutOn(14784) ? (_purpose != t) : (_purpose == t)),
                        onSelected: (_) => setState(() => _purpose = t),
                      );
                    }).toList(),
                  ),
                  if ((mutOn(14785) ? (_purpose != 'SessionPackage') : (_purpose == 'SessionPackage'))) ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _trainerId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: (mutOn(14786) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Trainer',
                      ),
                      items: [
                        for (final t in trainers)
                          DropdownMenuItem(
                            value: t.id,
                            child: Text('${t.firstName} ${t.lastName}'.trim()),
                          ),
                      ],
                      onChanged: (v) => setState(() => _trainerId = v),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      initialValue: _sessionCount,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: (mutOn(14787) ? (!(isArabic)) : (isArabic)) ? 'عدد الحصص' : 'Sessions',
                      ),
                      items: [
                        for (final n in _sessionCountOptions)
                          DropdownMenuItem(
                            value: n,
                            child: Text((mutOn(14788) ? (!(isArabic)) : (isArabic)) ? sessionsAr(n) : '$n sessions'),
                          ),
                      ],
                      onChanged: (v) => setState(
                          () => _sessionCount = v ?? (mutOn(14789) ? (_sessionCountOptions.last) : (_sessionCountOptions.first))),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: (mutOn(14790) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الدفع' : 'Record Payment',
              isLoading: _loading,
              onPressed: _submit,
            ),
          ),
        ],
      )),
    );
  }
}
