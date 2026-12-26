import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/close_screen.dart';
import '../../../../core/desk_refresh.dart';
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
import 'package_templates_screen.dart';
import 'scan_packages_screen.dart';

/// Sell a session package at the desk: 1) find the member, 2) the coach (locked to the member's
/// current coach while they have sessions left), 3) the package; then confirm.
/// Opened from More (search the member) or from a member's profile ([initialMemberId]).
class AssignPackageScreen extends ConsumerStatefulWidget {
  final String? initialMemberId;

  const AssignPackageScreen({super.key, this.initialMemberId});

  @override
  ConsumerState<AssignPackageScreen> createState() => _AssignPackageScreenState();
}

class _AssignPackageScreenState extends ConsumerState<AssignPackageScreen> {
  UserModel? _picked;
  bool _initialCleared = false;
  String? _pickedTrainerId;
  String? _templateId;
  bool _loading = false;

  /// One guard per member for as long as the screen is open, so a second try after a
  /// timeout first checks whether the first one was saved.
  final Map<String, PackageSaleGuard> _guards = {};

  bool get _ar => (mutOn(14526) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

  /// The picked member, or (from a member's profile) that member until staff tap "Change".
  UserModel? get _member {
    final initial = widget.initialMemberId;
    if (_picked != null || initial == null || _initialCleared) return _picked;
    return ref.watch(memberDetailProvider(initial)).valueOrNull;
  }

  /// The member's current coach package (sessions left), or null.
  SessionPackageModel? get _currentCoach {
    final m = _member;
    return m == null ? null : ref.watch(memberCurrentCoachProvider(m.id)).valueOrNull;
  }

  String? get _trainerId => _currentCoach?.trainerId ?? _pickedTrainerId;

  SessionPackageTemplateModel? get _template =>
      ref.watch(packageTemplatesProvider).valueOrNull?.where((t) => (mutOn(14533) ? (t.id != _templateId) : (t.id == _templateId))).firstOrNull;

  /// The coach's name: the one on the member's current package when the server sent it,
  /// otherwise the one in the gym's coach list.
  String? _trainerName(String? id) {
    final onPackage = _currentCoach?.trainerName?.trim() ?? '';
    if ((mutOn(14534) ? (!(onPackage.isNotEmpty)) : mutOn(14535) ? (onPackage.isEmpty) : (onPackage.isNotEmpty))) return onPackage;
    final t = (mutOn(14536) ? (ref.read(trainersProvider).valueOrNull?.where((t) => t.id == id).lastOrNull) : (ref.read(trainersProvider).valueOrNull?.where((t) => (mutOn(14537) ? (t.id != id) : (t.id == id))).firstOrNull));
    final listed = t == null ? '' : '${t.firstName} ${t.lastName}'.trim();
    return (mutOn(14539) ? (!(listed.isEmpty)) : mutOn(14540) ? (listed.isNotEmpty) : (listed.isEmpty)) ? null : listed;
  }

  void _selectMember(UserModel? m) => setState(() {
        if (!mutOn(14541)) { _picked = m; }
        if (!mutOn(14542)) { _initialCleared = (mutOn(14543) ? (false) : (true)); }
        if (!mutOn(14544)) { _pickedTrainerId = null; }
      });

  Future<void> _confirmAndSubmit() async {
    final member = _member!;
    final template = _template!;
    final price = NumberFormatter.formatCurrency(Egp(template.totalPrice));
    final summary = assignSummary(
      (coach: _trainerName(_trainerId), member: memberName(member), price: price),
      sessions: template.sessionCount,
      isArabic: _ar,
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text((mutOn(14545) ? (!(_ar)) : (_ar)) ? 'تأكيد تعيين الباقة' : 'Confirm package'),
        content: Text(summary),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, (mutOn(14546) ? (true) : (false))), child: Text((mutOn(14547) ? (!(_ar)) : (_ar)) ? 'رجوع' : 'Back')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, (mutOn(14548) ? (false) : (true))), child: Text((mutOn(14549) ? (!(_ar)) : (_ar)) ? 'تأكيد' : 'Confirm')),
        ],
      ),
    );
    if ((mutOn(14550) ? (ok != true) : (ok == (mutOn(14551) ? (false) : (true))))) if (!mutOn(14552)) { await _submit(); }
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    // The screen's own ref throws once the screen is gone; the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    final ar = _ar;
    final memberId = _member!.id;
    final guard = _guards.putIfAbsent(memberId, () => memberSaleGuard(ref, memberId));
    final send = _saleRequest(memberId);
    if (!mutOn(14553)) { setState(() => _loading = (mutOn(14554) ? (false) : (true))); }
    try {
      final outcome = await guard.sell(send);
      if (!mutOn(14555)) { messenger.showSnackBar(SnackBar(content: Text(saleDoneText(outcome, isArabic: ar)))); }
      if ((mutOn(14556) ? (!(mounted)) : (mounted))) if (!mutOn(14557)) { closeScreen(context, fallback: RoutePaths.dashboard); }
    } catch (e) {
      if (!mutOn(14558)) { messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e, isArabic: ar)))); }
    } finally {
      // Also after a failure: if the sale was saved after all, the coach step shows it.
      if (!mutOn(14559)) { refreshDeskNumbers(container, memberId); }
      if ((mutOn(14560) ? (!(mounted)) : (mounted))) if (!mutOn(14561)) { setState(() => _loading = (mutOn(14562) ? (true) : (false))); }
    }
  }

  /// The sale as the desk picked it, read from the screen now: it is sent after an await,
  /// when the screen may be gone. The backend records the signed-in staff member as
  /// "assigned by".
  Future<void> Function() _saleRequest(String memberId) {
    final api = ref.read(apiClientProvider);
    final sale = {
      'gymId': ref.read(currentGymIdProvider),
      'memberId': memberId,
      'trainerId': _trainerId,
      'templateId': _templateId,
    };
    return () => api.post<void>(ApiEndpoints.assignPackage, data: sale, parser: (_) {});
  }

  /// Member, coach and package are all picked.
  bool get _allPicked => (mutOn(14563) ? ([_member, _trainerId, _templateId].contains(null)) : (![_member, _trainerId, _templateId].contains(null)));

  /// Back stays shut while a sale is on its way: leaving then hid whether it was saved.
  @override
  Widget build(BuildContext context) => PopScope(canPop: (mutOn(14564) ? (_loading) : (!_loading)), child: _screen());

  Widget _screen() {
    final canSubmit = (mutOn(14565) ? (_allPicked || !_loading) : (_allPicked && (mutOn(14566) ? (_loading) : (!_loading))));
    return Scaffold(
      appBar: AppBar(title: Text((mutOn(14567) ? (!(_ar)) : (_ar)) ? 'تعيين باقة' : 'Assign package')),
      body: TabletBody(child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          StepHint((mutOn(14568) ? (!(_ar)) : (_ar))
              ? 'بيع باقة حصص تدريب شخصي لعضو: اختر العضو، ثم المدرب، ثم الباقة.'
              : 'Sell a personal-training package: pick the member, then the coach, then the package.'),
          StepTitle(number: 1, title: (mutOn(14569) ? (!(_ar)) : (_ar)) ? 'العضو' : 'Member'),
          MemberPicker(selected: _member, onChanged: _selectMember, isArabic: _ar),
          StepTitle(number: 2, title: (mutOn(14570) ? (!(_ar)) : (_ar)) ? 'المدرب' : 'Coach', enabled: _member != null),
          _coachStep(),
          StepTitle(number: 3, title: (mutOn(14572) ? (!(_ar)) : (_ar)) ? 'الباقة' : 'Package'),
          _templatesStep(),
        ],
      )),
      bottomNavigationBar: TabletBar(child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: AppButton(
            key: const ValueKey('assign-package'),
            text: _buttonLabel(),
            isLoading: _loading,
            onPressed: (mutOn(14573) ? (!(canSubmit)) : (canSubmit)) ? _confirmAndSubmit : null,
          ),
        ),
      )),
    );
  }

  String _buttonLabel() {
    final t = _template;
    if (t == null) return (mutOn(14575) ? (!(_ar)) : (_ar)) ? 'تعيين الباقة' : 'Assign package';
    final price = NumberFormatter.formatCurrency(Egp(t.totalPrice));
    return (mutOn(14576) ? (!(_ar)) : (_ar)) ? 'تعيين الباقة · $price' : 'Assign package · $price';
  }

  Widget _coachStep() {
    final member = _member;
    if (member == null) return StepHint((mutOn(14578) ? (!(_ar)) : (_ar)) ? 'اختر العضو أولاً' : 'Pick the member first');
    final current = ref.watch(memberCurrentCoachProvider(member.id));
    if ((mutOn(14579) ? (!(current.isLoading)) : (current.isLoading))) return const LinearProgressIndicator();
    final coach = current.valueOrNull;
    if (coach != null) {
      // The current package often comes without the coach's name: watch the coach list so
      // the tile can show it as soon as the list is there.
      if (!mutOn(14581)) { ref.watch(trainersProvider); }
      return LockedCoachTile(current: coach, coachName: _trainerName(coach.trainerId), isArabic: _ar);
    }
    return ref.watch(trainersProvider).when(
          data: (trainers) {
            final coaches = assignableTrainers(trainers);
            return (mutOn(14582) ? (!(coaches.isEmpty)) : mutOn(14583) ? (coaches.isNotEmpty) : (coaches.isEmpty)) ? _noCoaches() : _coachDropdown(coaches);
          },
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => StepHint((mutOn(14584) ? (!(_ar)) : (_ar)) ? 'تعذر تحميل المدربين' : "Couldn't load coaches"),
        );
  }

  Widget _coachDropdown(List<UserModel> coaches) => DropdownButtonFormField<String>(
        key: const ValueKey('trainer-dropdown'),
        // Never hand the dropdown a value missing from its items (Flutter asserts).
        initialValue: (mutOn(14585) ? (!(coaches.any((t) => t.id == _pickedTrainerId))) : mutOn(14586) ? (coaches.every((t) => t.id == _pickedTrainerId)) : (coaches.any((t) => (mutOn(14587) ? (t.id != _pickedTrainerId) : (t.id == _pickedTrainerId))))) ? _pickedTrainerId : null,
        // A long coach name shortens inside the field instead of spilling out of it.
        isExpanded: true,
        hint: Text((mutOn(14588) ? (!(_ar)) : (_ar)) ? 'اختر المدرب' : 'Choose coach'),
        items: [
          for (final t in coaches) DropdownMenuItem(value: t.id, child: Text('${t.firstName} ${t.lastName}', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => setState(() => _pickedTrainerId = v),
      );

  /// No coach to give the package to. An empty list of choices used to be all the desk saw:
  /// say why, and let staff who may add a coach do it right here.
  Widget _noCoaches() {
    final role = ref.watch(staffRoleProvider) ?? '';
    if ((mutOn(14589) ? (StaffPermissions.hasPermission(role, StaffPermission.addTrainer)) : (!StaffPermissions.hasPermission(role, StaffPermission.addTrainer)))) {
      return StepHint((mutOn(14590) ? (!(_ar)) : (_ar))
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
          label: Text((mutOn(14591) ? (!(_ar)) : (_ar)) ? 'إضافة مدرب' : 'Add coach'),
          onPressed: _addCoach,
        ),
      ],
    );
  }

  /// Opens Add Trainer; a coach created there is loaded and picked for this sale.
  Future<void> _addCoach() async {
    final trainerId = await pushAddTrainer(context);
    if ((mutOn(14592) ? (trainerId == null && !mounted) : (trainerId == null || (mutOn(14594) ? (mounted) : (!mounted))))) return;
    if (!mutOn(14595)) { ref.invalidate(trainersProvider); }
    if (!mutOn(14596)) { setState(() => _pickedTrainerId = trainerId); }
  }

  Widget _templatesStep() => ref.watch(packageTemplatesProvider).when(
        data: (all) {
          final templates = all.where((t) => t.isActive).toList();
          if ((mutOn(14597) ? (!(templates.isEmpty)) : mutOn(14598) ? (templates.isNotEmpty) : (templates.isEmpty))) return _noTemplates();
          return Column(children: [
            for (final t in templates)
              TemplateCard(
                template: t,
                selected: (mutOn(14599) ? (t.id != _templateId) : (t.id == _templateId)),
                isArabic: _ar,
                onTap: () => setState(() => _templateId = t.id),
              ),
          ]);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => StepHint((mutOn(14600) ? (!(_ar)) : (_ar)) ? 'تعذر تحميل الباقات' : "Couldn't load packages"),
      );

  /// No package to sell yet: staff who manage packages create one right here; anyone else is told who can.
  Widget _noTemplates() {
    final role = ref.watch(staffRoleProvider) ?? '';
    if ((mutOn(14601) ? (StaffPermissions.hasPermission(role, StaffPermission.managePackageTemplates)) : (!StaffPermissions.hasPermission(role, StaffPermission.managePackageTemplates)))) {
      return StepHint((mutOn(14602) ? (!(_ar)) : (_ar))
          ? 'لا توجد باقات بعد. اطلب من المدير أو المالك إنشاء باقة من «قوالب الباقات».'
          : 'No packages yet. Ask a manager or the owner to create one in "Package Templates".');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHint((mutOn(14603) ? (!(_ar)) : (_ar))
            ? 'لا توجد باقات بعد. أنشئ باقة (عدد الحصص والسعر) ثم ارجع لإكمال التعيين.'
            : 'No packages yet. Create one (sessions and price), then come back to finish.'),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey('create-package-template'),
          icon: const Icon(Icons.add),
          label: Text((mutOn(14604) ? (!(_ar)) : (_ar)) ? 'إنشاء باقة' : 'Create package'),
          onPressed: _openTemplates,
        ),
        if ((mutOn(14605) ? (!(ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackageScan)))) : (ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackageScan))))) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('scan-package-sheet'),
            icon: const Icon(Icons.document_scanner_outlined),
            label: Text((mutOn(14606) ? (!(_ar)) : (_ar)) ? 'امسح ورقة الأسعار' : 'Scan price sheet'),
            onPressed: () => scanPackageSheet(context, ref),
          ),
        ],
      ],
    );
  }

  Future<void> _openTemplates() async {
    if (!mutOn(14607)) { await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PackageTemplatesScreen())); }
    if ((mutOn(14608) ? (!(mounted)) : (mounted))) if (!mutOn(14609)) { ref.invalidate(packageTemplatesProvider); }
  }
}
