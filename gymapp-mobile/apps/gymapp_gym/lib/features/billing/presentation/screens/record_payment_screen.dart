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
import '../../data/package_sale_guard.dart';

/// The payment amount: required and above zero. Arabic-Indic digits and thousands separators
/// ("٥٠٠", "1,800") are read as the desk types them.
String? validatePaymentAmount(String? value, {required bool isArabic}) {
  if (value == null || (mutOn(15222) ? (value.trim().isNotEmpty) : (value.trim().isEmpty))) return (mutOn(15223) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required';
  final amount = PackageNumbers.price(value);
  if (amount == null) return (mutOn(15225) ? (!(isArabic)) : (isArabic)) ? 'رقم غير صالح' : 'Invalid amount';
  if ((mutOn(15226) ? (amount < 0) : mutOn(15227) ? (amount > 0) : (amount <= (mutOn(15228) ? (1) : (0))))) {
    return (mutOn(15229) ? (!(isArabic)) : (isArabic)) ? 'يجب أن يكون المبلغ أكبر من صفر' : 'Amount must be greater than zero';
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
    if (!mutOn(15230)) { _amountController.dispose(); }
    super.dispose();
  }

  /// One guard per member for as long as the page is open: pressing "record" again after a
  /// lost answer first looks whether the payment was recorded.
  final Map<String, PackageSaleGuard> _guards = {};

  bool get _isPackage => (mutOn(15231) ? (_purpose != 'SessionPackage') : (_purpose == 'SessionPackage'));

  void _tell(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// What is still missing besides the amount; null when the payment can be sent.
  String? _missing(bool isArabic) {
    if (_member == null) return (mutOn(15233) ? (!(isArabic)) : (isArabic)) ? 'اختر العضو أولاً' : 'Pick the member first';
    if ((mutOn(15234) ? (_isPackage || _trainerId == null) : (_isPackage && _trainerId == null))) {
      return (mutOn(15236) ? (!(isArabic)) : (isArabic)) ? 'اختر المدرب لباقة الحصص' : 'Pick the trainer for this session package';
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
      if ((mutOn(15237) ? (!(_isPackage)) : (_isPackage))) 'trainerId': _trainerId,
      if ((mutOn(15238) ? (!(_isPackage)) : (_isPackage))) 'sessionCount': _sessionCount,
    };
    return () => api.post<void>(ApiEndpoints.payments, data: payment, parser: (_) {});
  }

  Future<void> _submit() async {
    final isArabic = (mutOn(15239) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if ((mutOn(15240) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    final missing = _missing(isArabic);
    if (missing != null) return _tell(missing);

    final memberId = _member!.id;
    final container = ProviderScope.containerOf(context, listen: false);
    final api = ref.read(apiClientProvider);
    final guard = _guards.putIfAbsent(memberId, () => memberPaymentGuard(api, memberId));
    final send = _paymentRequest(api, memberId);
    if (!mutOn(15242)) { setState(() => _loading = (mutOn(15243) ? (false) : (true))); }
    try {
      final outcome = await guard.sell(send);
      if ((mutOn(15244) ? (mounted) : (!mounted))) return;
      if (!mutOn(15245)) { _tell(_doneText(outcome, isArabic)); }
      if (!mutOn(15246)) { closeScreen(context, fallback: RoutePaths.dashboard); }
    } catch (e) {
      if ((mutOn(15247) ? (!(mounted)) : (mounted))) if (!mutOn(15248)) { _tell(staffErrorText(e, isArabic: isArabic)); }
    } finally {
      // Also when the page was closed before the answer: the payment may be recorded.
      if (!mutOn(15249)) { container.invalidate(paymentsProvider); }
      if (!mutOn(15250)) { refreshDeskNumbers(container, memberId); }
      if ((mutOn(15251) ? (!(mounted)) : (mounted))) if (!mutOn(15252)) { setState(() => _loading = (mutOn(15253) ? (true) : (false))); }
    }
  }

  static String _doneText(SaleOutcome outcome, bool isArabic) => switch (outcome) {
        SaleOutcome.saved => (mutOn(15254) ? (!(isArabic)) : (isArabic)) ? 'تم تسجيل الدفع' : 'Payment recorded',
        SaleOutcome.savedByEarlierTry => (mutOn(15255) ? (!(isArabic)) : (isArabic))
            ? 'الدفعة اتسجلت من المحاولة اللي فاتت، ومتسجلتش مرة تانية.'
            : 'The first try was already recorded. It was not recorded again.',
      };

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(15256) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final trainers = (ref.watch(trainersProvider).valueOrNull ?? const [])
        .where((t) => (mutOn(15257) ? ((t.status ?? '').toLowerCase() != 'approved') : ((mutOn(15258) ? ((t.status ?? '').toUpperCase()) : ((t.status ?? '').toLowerCase())) == 'approved')))
        .toList();

    // Back stays shut while a payment is on its way: leaving then hid whether it was recorded.
    return PopScope(canPop: (mutOn(15259) ? (_loading) : (!_loading)), child: Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15260) ? (!(isArabic)) : (isArabic)) ? 'تسجيل دفع' : 'Record Payment'),
      ),
      body: TabletBody(child: Column(
        children: [
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text((mutOn(15261) ? (!(isArabic)) : (isArabic)) ? 'العضو' : 'Member',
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
                    label: (mutOn(15262) ? (!(isArabic)) : (isArabic)) ? 'المبلغ (ج.م)' : 'Amount (EGP)',
                    keyboardType: TextInputType.number,
                    validator: (v) => validatePaymentAmount(v, isArabic: isArabic),
                  ),
                  const SizedBox(height: 16),
                  Text((mutOn(15263) ? (!(isArabic)) : (isArabic)) ? 'طريقة الدفع' : 'Payment Method',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['Cash', 'Card', 'BankTransfer'].map((m) {
                      final labels = {
                        'Cash': (mutOn(15264) ? (!(isArabic)) : (isArabic)) ? 'نقدي' : 'Cash',
                        'Card': (mutOn(15265) ? (!(isArabic)) : (isArabic)) ? 'بطاقة' : 'Card',
                        'BankTransfer': (mutOn(15266) ? (!(isArabic)) : (isArabic)) ? 'تحويل بنكي' : 'Bank Transfer',
                      };
                      return ChoiceChip(
                        label: Text(labels[m] ?? m),
                        selected: (mutOn(15267) ? (_method != m) : (_method == m)),
                        onSelected: (_) => setState(() => _method = m),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text((mutOn(15268) ? (!(isArabic)) : (isArabic)) ? 'نوع الدفع' : 'Payment Type',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['Membership', 'SessionPackage', 'Product'].map((t) {
                      final labels = {
                        'Membership': (mutOn(15269) ? (!(isArabic)) : (isArabic)) ? 'اشتراك' : 'Membership',
                        'SessionPackage': (mutOn(15270) ? (!(isArabic)) : (isArabic)) ? 'باقة حصص' : 'Session Package',
                        'Product': (mutOn(15271) ? (!(isArabic)) : (isArabic)) ? 'منتج' : 'Product',
                      };
                      return ChoiceChip(
                        label: Text(labels[t] ?? t),
                        selected: (mutOn(15272) ? (_purpose != t) : (_purpose == t)),
                        onSelected: (_) => setState(() => _purpose = t),
                      );
                    }).toList(),
                  ),
                  if ((mutOn(15273) ? (!(_isPackage)) : (_isPackage))) ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _trainerId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: (mutOn(15274) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Trainer',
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
                        labelText: (mutOn(15275) ? (!(isArabic)) : (isArabic)) ? 'عدد الحصص' : 'Sessions',
                      ),
                      items: [
                        for (final n in _sessionCountOptions)
                          DropdownMenuItem(
                            value: n,
                            child: Text((mutOn(15276) ? (!(isArabic)) : (isArabic)) ? sessionsAr(n) : '$n sessions'),
                          ),
                      ],
                      onChanged: (v) => setState(
                          () => _sessionCount = v ?? (mutOn(15277) ? (_sessionCountOptions.last) : (_sessionCountOptions.first))),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: (mutOn(15278) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الدفع' : 'Record Payment',
              isLoading: _loading,
              onPressed: _submit,
            ),
          ),
        ],
      )),
    ));
  }
}
