import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/close_screen.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../members/presentation/providers/members_provider.dart';
import '../../../members/presentation/widgets/assign_trainer_form.dart';
import '../../../members/presentation/widgets/current_coach.dart';
import '../../../members/presentation/widgets/member_picker.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';
import '../../../trainers/presentation/screens/add_trainer_screen.dart';
import '../../data/package_sale_guard.dart';
import '../providers/billing_provider.dart';
import '../widgets/assign_package_sections.dart';
import '../widgets/sale_choices.dart';
import '../widgets/sale_fields.dart';
import 'package_templates_screen.dart';
import 'scan_packages_screen.dart';

/// Sell a session package at the desk: 1) find the member, 2) the coach (locked to the member's
/// current coach while they have sessions left), 3) the package, 4) how it was
/// paid (the money goes into the gym's income with the sale); then confirm.
/// The one place the desk sells: the gym's packages, another number and price, or the free trial.
/// Opened from More (search the member), from a member's profile ([initialMemberId]), or from what
/// an interested member asked for ([initialTemplateId], [initialTrainerId]).
class AssignPackageScreen extends ConsumerStatefulWidget {
  final String? initialMemberId;
  final String? initialTemplateId;
  final String? initialTrainerId;

  const AssignPackageScreen({super.key, this.initialMemberId, this.initialTemplateId, this.initialTrainerId});

  @override
  ConsumerState<AssignPackageScreen> createState() => _AssignPackageScreenState();
}

class _AssignPackageScreenState extends ConsumerState<AssignPackageScreen> {
  UserModel? _picked;
  bool _initialCleared = false;
  late String? _pickedTrainerId = widget.initialTrainerId;
  final _formKey = GlobalKey<FormState>();

  /// What is sold and what was received for it.
  final _draft = AssignTrainerDraft();

  /// The package the member asked for, until the desk picks: the list may still be loading.
  late String? _askedFor = widget.initialTemplateId;
  bool _loading = false;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  /// One guard per member for as long as the screen is open, so a second try after a
  /// timeout first checks whether the first one was saved.
  final Map<String, PackageSaleGuard> _guards = {};

  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';

  /// The picked member, or (from a member's profile) that member until staff tap "Change".
  UserModel? get _member {
    final initial = widget.initialMemberId;
    if (_picked != null || initial == null || _initialCleared) return _picked;
    return ref.watch(memberDetailProvider(initial)).valueOrNull;
  }

  /// The member's current coach package (sessions left), or null: also when that coach left the gym.
  SessionPackageModel? get _currentCoach {
    final m = _member;
    final package = m == null ? null : ref.watch(memberCurrentCoachProvider(m.id)).valueOrNull;
    return package == null || package.coachLeft ? null : package;
  }

  String? get _trainerId => _currentCoach?.trainerId ?? _pickedTrainerId;

  /// The gym's packages for sale; the one the member asked for is picked as soon as they are here.
  List<SessionPackageTemplateModel> _forSale(List<SessionPackageTemplateModel> all) {
    final templates = all.where((t) => t.isActive).toList();
    final asked = templates.where((t) => t.id == _askedFor).firstOrNull;
    if (asked != null) _draft.pickTemplate(asked);
    _askedFor = null;
    return templates;
  }

  void _pick(void Function() choice) => setState(choice);

  /// The coach's name: the one on the member's current package when the server sent it,
  /// otherwise the one in the gym's coach list.
  String? _trainerName(String? id) {
    final onPackage = _currentCoach?.trainerName?.trim() ?? '';
    if (onPackage.isNotEmpty) return onPackage;
    final t = ref.read(trainersProvider).valueOrNull?.where((t) => t.id == id).firstOrNull;
    final listed = t == null ? '' : '${t.firstName} ${t.lastName}'.trim();
    return listed.isEmpty ? null : listed;
  }

  void _selectMember(UserModel? m) => setState(() {
        _picked = m;
        _initialCleared = true;
        _pickedTrainerId = null;
      });

  Future<void> _confirmAndSubmit() async {
    if (!_formKey.currentState!.validateInView()) return;
    if (_draft.isGift && !await confirmGift(context)) return;
    if (!mounted) return;
    final summary = assignSummary(
      (coach: _trainerName(_trainerId), member: memberName(_member!), price: _draft.isPaid ? moneyText(_draft.totalPrice!, isArabic: _ar) : null),
      sessions: _draft.sessionCount!,
      isArabic: _ar,
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_ar ? 'تأكيد البيع' : 'Confirm the sale'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(summary), const SizedBox(height: 8), Text(saleMoneyText(_draft, isArabic: _ar))],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(_ar ? 'رجوع' : 'Back')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(_ar ? 'تأكيد' : 'Confirm')),
        ],
      ),
    );
    if (ok == true) await _submit();
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    // The screen's own ref throws once the screen is gone; the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    final ar = _ar;
    final memberId = _member!.id;
    final guard = _guards.putIfAbsent(memberId, () => memberSaleGuard(ref.read(apiClientProvider), memberId));
    _draft.trainerId = _trainerId;
    final sell = quickAssignSale(ref, _draft);
    setState(() => _loading = true);
    try {
      final outcome = await guard.sell(() => sell(memberId));
      messenger.showSnackBar(SnackBar(content: Text(saleDoneText(outcome, isArabic: ar))));
      if (mounted) closeScreen(context, fallback: RoutePaths.dashboard);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e, isArabic: ar))));
    } finally {
      // Also after a failure: if the sale was saved after all, the coach step shows it.
      refreshDeskNumbers(container, memberId);
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Member, coach and package are all picked.
  bool get _allPicked =>
      _member != null && _trainerId != null && (_draft.template != null || _draft.isTyped || _draft.isTrial);

  /// Back stays shut while a sale is on its way: leaving then hid whether it was saved.
  @override
  Widget build(BuildContext context) => PopScope(canPop: !_loading, child: _screen());

  List<Widget> _paymentStep() => [
        StepTitle(number: 4, title: _ar ? 'الدفع' : 'Payment'),
        SalePaymentFields(draft: _draft, isArabic: _ar, onChanged: () => setState(() {})),
      ];

  Widget _screen() {
    final canSubmit = _allPicked && !_loading;
    return Scaffold(
      appBar: AppBar(title: Text(_ar ? 'بيع باقة' : 'Sell a package')),
      body: TabletBody(child: Form(key: _formKey, child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          StepHint(_ar
              ? 'بيع باقة حصص تدريب شخصي لعضو: اختر العضو، ثم المدرب، ثم الباقة.'
              : 'Sell a personal-training package: pick the member, then the coach, then the package.'),
          StepTitle(number: 1, title: _ar ? 'العضو' : 'Member'),
          MemberPicker(selected: _member, onChanged: _selectMember, isArabic: _ar),
          if (_member case final member?) StillOwesNote(memberId: member.id, isArabic: _ar),
          StepTitle(number: 2, title: _ar ? 'المدرب' : 'Coach', enabled: _member != null),
          _coachStep(),
          StepTitle(number: 3, title: _ar ? 'الباقة' : 'Package'),
          _templatesStep(),
          if (_draft.isPaid) ..._paymentStep(),
        ],
      ))),
      bottomNavigationBar: TabletBar(child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: AppButton(
            key: const ValueKey('assign-package'),
            text: _buttonLabel(),
            isLoading: _loading,
            onPressed: canSubmit ? _confirmAndSubmit : null,
          ),
        ),
      )),
    );
  }

  String _buttonLabel() {
    final sell = _ar ? 'بيع الباقة' : 'Sell the package';
    return _draft.isPaid ? '$sell · ${moneyText(_draft.totalPrice!, isArabic: _ar)}' : sell;
  }

  Widget _coachStep() {
    final member = _member;
    if (member == null) return StepHint(_ar ? 'اختر العضو أولاً' : 'Pick the member first');
    final current = ref.watch(memberCurrentCoachProvider(member.id));
    if (current.isLoading) return const LinearProgressIndicator();
    final coach = _currentCoach;
    if (coach != null) {
      // The current package often comes without the coach's name: watch the coach list so
      // the tile can show it as soon as the list is there.
      ref.watch(trainersProvider);
      return LockedCoachTile(current: coach, coachName: _trainerName(coach.trainerId), isArabic: _ar);
    }
    return ref.watch(trainersProvider).when(
          data: (trainers) {
            final coaches = assignableTrainers(trainers);
            if (coaches.isEmpty) return _noCoaches();
            return current.valueOrNull == null
                ? _coachDropdown(coaches)
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    StepHint(coachLeftText(isArabic: _ar)),
                    const SizedBox(height: 8),
                    _coachDropdown(coaches),
                  ]);
          },
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => StepHint(_ar ? 'تعذر تحميل المدربين' : "Couldn't load coaches"),
        );
  }

  Widget _coachDropdown(List<UserModel> coaches) => DropdownButtonFormField<String>(
        key: const ValueKey('trainer-dropdown'),
        // Never hand the dropdown a value missing from its items (Flutter asserts).
        initialValue: coaches.any((t) => t.id == _pickedTrainerId) ? _pickedTrainerId : null,
        // A long coach name shortens inside the field instead of spilling out of it.
        isExpanded: true,
        hint: Text(_ar ? 'اختر المدرب' : 'Choose coach'),
        items: [
          for (final t in coaches) DropdownMenuItem(value: t.id, child: Text('${t.firstName} ${t.lastName}', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => setState(() => _pickedTrainerId = v),
      );

  /// No coach to give the package to. An empty list of choices used to be all the desk saw:
  /// say why, and let staff who may add a coach do it right here.
  Widget _noCoaches() {
    final role = ref.watch(staffRoleProvider) ?? '';
    if (!StaffPermissions.hasPermission(role, StaffPermission.addTrainer)) {
      return StepHint(_ar
          ? 'مفيش مدربين في الجيم لسه. اطلب من المدير أو المالك يضيف مدرب.'
          : 'No coaches yet. Ask a manager or the owner to add one.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHint(noCoachesText(_ar)),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey('add-coach'),
          icon: const Icon(Icons.person_add),
          label: Text(_ar ? 'إضافة مدرب' : 'Add coach'),
          onPressed: _addCoach,
        ),
      ],
    );
  }

  /// Opens Add Trainer; a coach created there is loaded and picked for this sale.
  Future<void> _addCoach() async {
    final trainerId = await pushAddTrainer(context);
    if (trainerId == null || !mounted) return;
    ref.invalidate(trainersProvider);
    setState(() => _pickedTrainerId = trainerId);
  }

  Widget _templatesStep() => ref.watch(packageTemplatesProvider).when(
        data: (all) {
          final templates = _forSale(all);
          return _choices([
            if (templates.isEmpty) ...[_noTemplates(), const SizedBox(height: 12)],
            for (final t in templates)
              TemplateCard(
                template: t,
                selected: t.id == _draft.template?.id,
                isArabic: _ar,
                onTap: () => _pick(() => _draft.pickTemplate(t)),
              ),
          ]);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => _choices([
          StepHint(_ar ? 'تعذر تحميل الباقات' : "Couldn't load packages"),
          const SizedBox(height: 12),
        ]),
      );

  /// The gym's packages, then another number and price, and the free trial.
  Widget _choices(List<Widget> ofTheList) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ...ofTheList,
        OtherSaleCard(
          key: const ValueKey('sell-another-size'),
          title: anotherSizeText(_ar),
          selected: _draft.isTyped,
          onTap: () => _pick(_draft.pickTyped),
        ),
        // The free trial is for somebody with no sessions left, once.
        if (_currentCoach == null && ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptTrialSessions)))
          OtherSaleCard(
            key: const ValueKey('sell-trial'),
            title: _ar ? 'حصص تجريبية مجانية' : 'Free trial',
            hint: _ar ? 'من 1 إلى 20 حصة، مرة واحدة لكل عضو' : '1–20 sessions, once per member',
            selected: _draft.isTrial,
            onTap: () => _pick(_draft.pickTrial),
          ),
        if (_draft.isTyped || _draft.isTrial) ...[
          const SizedBox(height: 8),
          TypedSaleFields(draft: _draft, isArabic: _ar, onChanged: () => setState(() {})),
        ],
      ]);

  /// No package to sell yet: staff who manage packages create one right here; anyone else is told who can.
  Widget _noTemplates() {
    final role = ref.watch(staffRoleProvider) ?? '';
    if (!StaffPermissions.hasPermission(role, StaffPermission.managePackageTemplates)) {
      return StepHint(_ar
          ? 'لا توجد باقات بعد. اطلب من المدير أو المالك إنشاء باقة من «قوالب الباقات».'
          : 'No packages yet. Ask a manager or the owner to create one in "Package Templates".');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHint(_ar
            ? 'لا توجد باقات بعد. أنشئ باقة (عدد الحصص والسعر) ثم ارجع لإكمال التعيين.'
            : 'No packages yet. Create one (sessions and price), then come back to finish.'),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey('create-package-template'),
          icon: const Icon(Icons.add),
          label: Text(_ar ? 'إنشاء باقة' : 'Create package'),
          onPressed: _openTemplates,
        ),
        if (ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackageScan))) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('scan-package-sheet'),
            icon: const Icon(Icons.document_scanner_outlined),
            label: Text(_ar ? 'امسح ورقة الأسعار' : 'Scan price sheet'),
            onPressed: () => scanPackageSheet(context, ref),
          ),
        ],
      ],
    );
  }

  Future<void> _openTemplates() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PackageTemplatesScreen()));
    if (mounted) ref.invalidate(packageTemplatesProvider);
  }
}
