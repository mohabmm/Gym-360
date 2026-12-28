import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../providers/billing_provider.dart';
import '../../../members/presentation/widgets/assign_trainer_form.dart' show noCoachesText;
import '../../../members/presentation/widgets/member_picker.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';
import '../../../../core/error_text.dart';
import '../package_numbers.dart';
import '../../../../core/close_screen.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/router.dart';
import '../../data/package_sale_guard.dart';

/// The payment amount: required and above zero. Arabic-Indic digits and thousands separators
/// ("٥٠٠", "1,800") are read as the desk types them.
String? validatePaymentAmount(String? value, {required bool isArabic}) {
  if (value == null || (mutOn(15612) ? (value.trim().isNotEmpty) : (value.trim().isEmpty))) return (mutOn(15613) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required';
  final amount = PackageNumbers.price(value);
  if (amount == null) return (mutOn(15615) ? (!(isArabic)) : (isArabic)) ? 'رقم غير صالح' : 'Invalid amount';
  if ((mutOn(15616) ? (amount < 0) : mutOn(15617) ? (amount > 0) : (amount <= (mutOn(15618) ? (1) : (0))))) {
    return (mutOn(15619) ? (!(isArabic)) : (isArabic)) ? 'يجب أن يكون المبلغ أكبر من صفر' : 'Amount must be greater than zero';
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
    if (!mutOn(15620)) { _amountController.dispose(); }
    super.dispose();
  }

  /// One guard per member for as long as the page is open: pressing "record" again after a
  /// lost answer first looks whether the payment was recorded.
  final Map<String, PackageSaleGuard> _guards = {};

  bool get _isPackage => (mutOn(15621) ? (_purpose != 'SessionPackage') : (_purpose == 'SessionPackage'));

  void _tell(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// What is still missing besides the amount; null when the payment can be sent.
  String? _missing(bool isArabic) {
    if (_member == null) return (mutOn(15623) ? (!(isArabic)) : (isArabic)) ? 'اختر العضو أولاً' : 'Pick the member first';
    if ((mutOn(15624) ? (_isPackage || _trainerId == null) : (_isPackage && _trainerId == null))) {
      return (mutOn(15626) ? (!(isArabic)) : (isArabic)) ? 'اختر المدرب لباقة الحصص' : 'Pick the trainer for this session package';
    }
    return null;
  }

  /// The payment as picked now: it is sent after an await, when the page may be gone.
  Future<void> Function() _paymentRequest(ApiClient api, String memberId) {
    final payment = {
      'gymId': ref.read(currentGymIdProvider),
      'memberId': memberId,
      'amount': PackageNumbers.price(_amountController.text) ?? 0,
      'paymentMethod': _method,
      'purpose': _purpose,
      if ((mutOn(15627) ? (!(_isPackage)) : (_isPackage))) 'trainerId': _trainerId,
      if ((mutOn(15628) ? (!(_isPackage)) : (_isPackage))) 'sessionCount': _sessionCount,
    };
    return () => api.post<void>(ApiEndpoints.payments, data: payment, parser: (_) {});
  }

  Future<void> _submit() async {
    final isArabic = (mutOn(15629) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if ((mutOn(15630) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    final missing = _missing(isArabic);
    if (missing != null) return _tell(missing);

    final memberId = _member!.id;
    final container = ProviderScope.containerOf(context, listen: false);
    final api = ref.read(apiClientProvider);
    final guard = _guards.putIfAbsent(memberId, () => memberPaymentGuard(api, memberId));
    final send = _paymentRequest(api, memberId);
    if (!mutOn(15632)) { setState(() => _loading = (mutOn(15633) ? (false) : (true))); }
    try {
      final outcome = await guard.sell(send);
      if ((mutOn(15634) ? (mounted) : (!mounted))) return;
      if (!mutOn(15635)) { _tell(_doneText(outcome, isArabic)); }
      if (!mutOn(15636)) { closeScreen(context, fallback: RoutePaths.dashboard); }
    } catch (e) {
      if ((mutOn(15637) ? (!(mounted)) : (mounted))) if (!mutOn(15638)) { _tell(staffErrorText(e, isArabic: isArabic)); }
    } finally {
      // Also when the page was closed before the answer: the payment may be recorded.
      if (!mutOn(15639)) { container.invalidate(paymentsProvider); }
      if (!mutOn(15640)) { refreshDeskNumbers(container, memberId); }
      if ((mutOn(15641) ? (!(mounted)) : (mounted))) if (!mutOn(15642)) { setState(() => _loading = (mutOn(15643) ? (true) : (false))); }
    }
  }

  static String _doneText(SaleOutcome outcome, bool isArabic) => switch (outcome) {
        SaleOutcome.saved => (mutOn(15644) ? (!(isArabic)) : (isArabic)) ? 'تم تسجيل الدفع' : 'Payment recorded',
        SaleOutcome.savedByEarlierTry => (mutOn(15645) ? (!(isArabic)) : (isArabic))
            ? 'الدفعة اتسجلت من المحاولة اللي فاتت، ومتسجلتش مرة تانية.'
            : 'The first try was already recorded. It was not recorded again.',
      };

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(15646) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    // Back stays shut while a payment is on its way: leaving then hid whether it was recorded.
    return PopScope(canPop: (mutOn(15647) ? (_loading) : (!_loading)), child: Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15648) ? (!(isArabic)) : (isArabic)) ? 'تسجيل دفع' : 'Record Payment'),
      ),
      body: TabletBody(child: Column(
        children: [
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text((mutOn(15649) ? (!(isArabic)) : (isArabic)) ? 'العضو' : 'Member',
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
                    label: (mutOn(15650) ? (!(isArabic)) : (isArabic)) ? 'المبلغ (ج.م)' : 'Amount (EGP)',
                    keyboardType: TextInputType.number,
                    validator: (v) => validatePaymentAmount(v, isArabic: isArabic),
                  ),
                  const SizedBox(height: 16),
                  Text((mutOn(15651) ? (!(isArabic)) : (isArabic)) ? 'طريقة الدفع' : 'Payment Method',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['Cash', 'Card', 'BankTransfer'].map((m) {
                      final labels = {
                        'Cash': (mutOn(15652) ? (!(isArabic)) : (isArabic)) ? 'نقدي' : 'Cash',
                        'Card': (mutOn(15653) ? (!(isArabic)) : (isArabic)) ? 'بطاقة' : 'Card',
                        'BankTransfer': (mutOn(15654) ? (!(isArabic)) : (isArabic)) ? 'تحويل بنكي' : 'Bank Transfer',
                      };
                      return ChoiceChip(
                        label: Text(labels[m] ?? m),
                        selected: (mutOn(15655) ? (_method != m) : (_method == m)),
                        onSelected: (_) => setState(() => _method = m),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text((mutOn(15656) ? (!(isArabic)) : (isArabic)) ? 'نوع الدفع' : 'Payment Type',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['Membership', 'SessionPackage', 'Product'].map((t) {
                      final labels = {
                        'Membership': (mutOn(15657) ? (!(isArabic)) : (isArabic)) ? 'اشتراك' : 'Membership',
                        'SessionPackage': (mutOn(15658) ? (!(isArabic)) : (isArabic)) ? 'باقة حصص' : 'Session Package',
                        'Product': (mutOn(15659) ? (!(isArabic)) : (isArabic)) ? 'منتج' : 'Product',
                      };
                      return ChoiceChip(
                        label: Text(labels[t] ?? t),
                        selected: (mutOn(15660) ? (_purpose != t) : (_purpose == t)),
                        onSelected: (_) => setState(() => _purpose = t),
                      );
                    }).toList(),
                  ),
                  if ((mutOn(15661) ? (!(_isPackage)) : (_isPackage))) ...[const SizedBox(height: 16), _packageFields(isArabic)],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: (mutOn(15662) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الدفع' : 'Record Payment',
              isLoading: _loading,
              onPressed: _submit,
            ),
          ),
        ],
      )),
    ));
  }

  /// A payment for sessions also names the coach and how many.
  Widget _packageFields(bool isArabic) => ref.watch(trainersProvider).when(
        data: (all) {
          final coaches = all.where((t) => (mutOn(15663) ? ((t.status ?? '').toLowerCase() != 'approved') : ((mutOn(15664) ? ((t.status ?? '').toUpperCase()) : ((t.status ?? '').toLowerCase())) == 'approved'))).toList();
          if ((mutOn(15665) ? (!(coaches.isEmpty)) : mutOn(15666) ? (coaches.isNotEmpty) : (coaches.isEmpty))) return Text(noCoachesText(isArabic));
          return Column(children: [
            _coachField(coaches, isArabic),
            const SizedBox(height: 16),
            _sessionsField(isArabic),
          ]);
        },
        loading: () => const LinearProgressIndicator(),
        error: (_, __) => DeskLoadFailed(
          (mutOn(15667) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل المدربين' : 'Could not load coaches',
          onRetry: () => ref.invalidate(trainersProvider),
        ),
      );

  Widget _coachField(List<UserModel> coaches, bool isArabic) => DropdownButtonFormField<String>(
        // Never hand the dropdown a value missing from its items (Flutter asserts).
        initialValue: (mutOn(15668) ? (!(coaches.any((t) => t.id == _trainerId))) : mutOn(15669) ? (coaches.every((t) => t.id == _trainerId)) : (coaches.any((t) => (mutOn(15670) ? (t.id != _trainerId) : (t.id == _trainerId))))) ? _trainerId : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: (mutOn(15671) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Trainer'),
        items: [
          for (final t in coaches) DropdownMenuItem(value: t.id, child: Text('${t.firstName} ${t.lastName}'.trim())),
        ],
        onChanged: (v) => setState(() => _trainerId = v),
      );

  Widget _sessionsField(bool isArabic) => DropdownButtonFormField<int>(
        initialValue: _sessionCount,
        isExpanded: true,
        decoration: InputDecoration(labelText: (mutOn(15672) ? (!(isArabic)) : (isArabic)) ? 'عدد الحصص' : 'Sessions'),
        items: [
          for (final n in _sessionCountOptions)
            DropdownMenuItem(value: n, child: Text((mutOn(15673) ? (!(isArabic)) : (isArabic)) ? sessionsAr(n) : '$n sessions')),
        ],
        onChanged: (v) => setState(() => _sessionCount = v ?? (mutOn(15674) ? (_sessionCountOptions.last) : (_sessionCountOptions.first))),
      );
}
