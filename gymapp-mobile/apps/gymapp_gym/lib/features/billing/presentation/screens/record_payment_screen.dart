import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../providers/billing_provider.dart';
import '../../../members/presentation/widgets/assign_trainer_form.dart';
import '../../../members/presentation/widgets/current_coach.dart';
import '../../../members/presentation/widgets/member_picker.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';
import '../../../../core/error_text.dart';
import '../package_money.dart';
import '../package_numbers.dart';
import '../../../../core/close_screen.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/router.dart';
import '../../data/package_sale_guard.dart';

/// The payment amount: required and above zero. Arabic-Indic digits and thousands separators
/// ("٥٠٠", "1,800") are read as the desk types them.
String? validatePaymentAmount(String? value, {required bool isArabic}) {
  if (value == null || value.trim().isEmpty) return isArabic ? 'مطلوب' : 'Required';
  final amount = PackageNumbers.price(value);
  if (amount == null) return isArabic ? 'رقم غير صالح' : 'Invalid amount';
  if (amount <= 0) {
    return isArabic ? 'يجب أن يكون المبلغ أكبر من صفر' : 'Amount must be greater than zero';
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

  /// Which package the money is for: one the member already has, or [_newPackage]. Null until
  /// the desk says: money for a package the member had used to give them a second one.
  String? _paidFor;
  static const _newPackage = 'new';
  bool _loading = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  /// One guard per member for as long as the page is open: pressing "record" again after a
  /// lost answer first looks whether the payment was recorded.
  final Map<String, PackageSaleGuard> _guards = {};

  bool get _isPackage => _purpose == 'SessionPackage';

  /// The packages sold to the member, used up ones too (some pay at the end). Null when there is
  /// nothing to ask: no member yet, or money that is not for a package.
  AsyncValue<List<SessionPackageModel>>? get _bought {
    final id = _member?.id;
    return id == null || !_isPackage ? null : ref.watch(memberBoughtPackagesProvider(id));
  }

  /// Not read yet, or not loaded: that is not "she has none", which would sell her a new package.
  bool get _arePackagesUnknown => _bought != null && !_bought!.hasValue;

  List<SessionPackageModel> get _boughtPackages => _bought?.valueOrNull ?? const [];

  bool get _isNewPackage => _isPackage && !_arePackagesUnknown && (_paidFor == _newPackage || _boughtPackages.isEmpty);

  /// The package the member has that the money is for.
  SessionPackageModel? get _paidPackage =>
      _isPackage ? _boughtPackages.where((p) => p.id == _paidFor).firstOrNull : null;

  void _tell(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// What is still missing besides the amount; null when the payment can be sent.
  String? _missing(bool isArabic) {
    if (_member == null) return isArabic ? 'اختر العضو أولاً' : 'Pick the member first';
    if (_arePackagesUnknown) {
      return isArabic ? 'استنى باقات العضو تتحمّل الأول' : "Wait for the member's packages to load first";
    }
    if (_isPackage && !_isNewPackage && _paidPackage == null) {
      return isArabic ? 'اختر الدفعة دي لأنهي باقة' : 'Pick which package this payment is for';
    }
    if (_isNewPackage && _trainerId == null) {
      return isArabic ? 'اختر المدرب لباقة الحصص' : 'Pick the trainer for this session package';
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
      if (_isNewPackage) 'trainerId': _trainerId,
      if (_isNewPackage) 'sessionCount': _sessionCount,
      if (_paidPackage case final package?) 'referenceId': package.id,
    };
    return () => api.post<void>(ApiEndpoints.payments, data: payment, parser: (_) {});
  }

  Future<void> _submit() async {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    if (!_formKey.currentState!.validateInView()) return;
    final missing = _missing(isArabic);
    if (missing != null) return _tell(missing);
    final amount = PackageNumbers.price(_amountController.text) ?? 0;
    if (!await confirmPackagePayment(context, _paidPackage, amount) || !mounted) return;

    final memberId = _member!.id;
    final container = ProviderScope.containerOf(context, listen: false);
    final api = ref.read(apiClientProvider);
    final guard = _guards.putIfAbsent(memberId, () => memberPaymentGuard(api, memberId));
    final send = _paymentRequest(api, memberId);
    setState(() => _loading = true);
    try {
      final outcome = await guard.sell(send);
      if (!mounted) return;
      _tell(_doneText(outcome, isArabic));
      closeScreen(context, fallback: RoutePaths.dashboard);
    } catch (e) {
      if (mounted) _tell(staffErrorText(e, isArabic: isArabic));
    } finally {
      // Also when the page was closed before the answer: the payment may be recorded.
      container.invalidate(paymentsProvider);
      refreshDeskNumbers(container, memberId);
      if (mounted) setState(() => _loading = false);
    }
  }

  static String _doneText(SaleOutcome outcome, bool isArabic) => switch (outcome) {
        SaleOutcome.saved => isArabic ? 'تم تسجيل الدفع' : 'Payment recorded',
        SaleOutcome.savedByEarlierTry => isArabic
            ? 'الدفعة اتسجلت من المحاولة اللي فاتت، ومتسجلتش مرة تانية.'
            : 'The first try was already recorded. It was not recorded again.',
      };

  void _pickMember(UserModel? member) => setState(() {
        _member = member;
        _paidFor = null;
      });

  Widget _boughtChoice(AsyncValue<List<SessionPackageModel>> bought, bool isArabic) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: bought.when(
          data: (packages) => packages.isEmpty ? const SizedBox.shrink() : _paidForChoice(packages, isArabic),
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => DeskLoadFailed(
            isArabic ? 'تعذر تحميل باقات العضو' : "Could not load the member's packages",
            onRetry: () => ref.invalidate(memberAllPackagesProvider(_member!.id)),
          ),
        ),
      );

  /// "The one they have (12 sessions, 5 left)" or a new package.
  Widget _paidForChoice(List<SessionPackageModel> bought, bool isArabic) {
    String left(SessionPackageModel p) => switch ((p.remainingSessions, isArabic)) {
          (0, true) => 'خلصت',
          (0, false) => 'used up',
          (final n, true) => 'باقي ${sessionsAr(n)}',
          (final n, false) => '$n left',
        };
    String label(SessionPackageModel p) =>
        ['${packageDisplayName(p.name, isArabic)} (${left(p)})', p.moneyText(isArabic: isArabic)].nonNulls.join(' · ');
    ChoiceChip chip(String id, String text) => ChoiceChip(
          label: Text(text),
          selected: _paidFor == id,
          onSelected: (_) => setState(() => _paidFor = id),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(isArabic ? 'الدفعة دي لأنهي باقة؟' : 'Which package is this payment for?',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          // Who still owes first; a paid one is there for the rare second payment.
          for (final p in [...bought.where((p) => p.isOwed), ...bought.where((p) => !p.isOwed)]) chip(p.id, label(p)),
          chip(_newPackage, isArabic ? 'باقة جديدة' : 'A new package'),
        ]),
      ]);
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);

    // Back stays shut while a payment is on its way: leaving then hid whether it was recorded.
    return PopScope(canPop: !_loading, child: Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'تسجيل دفع' : 'Record Payment'),
      ),
      body: TabletBody(child: Column(
        children: [
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(isArabic ? 'العضو' : 'Member',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  MemberPicker(
                    selected: _member,
                    onChanged: _pickMember,
                    isArabic: isArabic,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _amountController,
                    label: isArabic ? 'المبلغ (ج.م)' : 'Amount (EGP)',
                    keyboardType: TextInputType.number,
                    validator: (v) => validatePaymentAmount(v, isArabic: isArabic),
                  ),
                  const SizedBox(height: 16),
                  Text(isArabic ? 'طريقة الدفع' : 'Payment Method',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final MapEntry(key: m, value: (ar, en)) in kAssignPaymentMethods.entries)
                        ChoiceChip(
                          label: Text(isArabic ? ar : en),
                          selected: _method == m,
                          onSelected: (_) => setState(() => _method = m),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(isArabic ? 'نوع الدفع' : 'Payment Type',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['Membership', 'SessionPackage', 'Product'].map((t) {
                      final labels = {
                        'Membership': isArabic ? 'اشتراك' : 'Membership',
                        'SessionPackage': isArabic ? 'باقة حصص' : 'Session Package',
                        'Product': isArabic ? 'منتج' : 'Product',
                      };
                      return ChoiceChip(
                        label: Text(labels[t] ?? t),
                        selected: _purpose == t,
                        onSelected: (_) => setState(() => _purpose = t),
                      );
                    }).toList(),
                  ),
                  if (_bought case final bought?) _boughtChoice(bought, isArabic),
                  if (_isNewPackage) ...[const SizedBox(height: 16), _packageFields(isArabic)],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: isArabic ? 'تسجيل الدفع' : 'Record Payment',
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
          final coaches = all.where((t) => (t.status ?? '').toLowerCase() == 'approved').toList();
          if (coaches.isEmpty) return Text(noCoachesText(isArabic));
          return Column(children: [
            _coachField(coaches, isArabic),
            const SizedBox(height: 16),
            _sessionsField(isArabic),
          ]);
        },
        loading: () => const LinearProgressIndicator(),
        error: (_, __) => DeskLoadFailed(
          isArabic ? 'تعذر تحميل المدربين' : 'Could not load coaches',
          onRetry: () => ref.invalidate(trainersProvider),
        ),
      );

  Widget _coachField(List<UserModel> coaches, bool isArabic) => DropdownButtonFormField<String>(
        // Never hand the dropdown a value missing from its items (Flutter asserts).
        initialValue: coaches.any((t) => t.id == _trainerId) ? _trainerId : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: isArabic ? 'المدرب' : 'Trainer'),
        items: [
          for (final t in coaches) DropdownMenuItem(value: t.id, child: Text('${t.firstName} ${t.lastName}'.trim())),
        ],
        onChanged: (v) => setState(() => _trainerId = v),
      );

  Widget _sessionsField(bool isArabic) => DropdownButtonFormField<int>(
        initialValue: _sessionCount,
        isExpanded: true,
        decoration: InputDecoration(labelText: isArabic ? 'عدد الحصص' : 'Sessions'),
        items: [
          for (final n in _sessionCountOptions)
            DropdownMenuItem(value: n, child: Text(isArabic ? sessionsAr(n) : '$n sessions')),
        ],
        onChanged: (v) => setState(() => _sessionCount = v ?? _sessionCountOptions.first),
      );
}
