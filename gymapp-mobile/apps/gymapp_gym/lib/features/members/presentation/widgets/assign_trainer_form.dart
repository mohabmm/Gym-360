import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../billing/data/package_sale_guard.dart';
import '../../../billing/presentation/providers/billing_provider.dart';
import '../../../billing/presentation/sale_draft.dart';
import '../../../billing/presentation/widgets/assign_package_sections.dart' show saleDoneText;
import '../../../billing/presentation/widgets/sale_fields.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';

export '../../../billing/presentation/sale_draft.dart';

/// Coach picker, session count, and optional price/payment fields. Place inside a [Form].
class AssignTrainerFields extends StatelessWidget {
  final AssignTrainerDraft draft;
  final List<UserModel> trainers;
  final bool isArabic;
  final bool allowTrial;

  /// The packages of the gym's list; without any the desk types the sessions and the price.
  final List<SessionPackageTemplateModel> templates;
  final VoidCallback onChanged;

  const AssignTrainerFields({
    super.key,
    required this.draft,
    required this.trainers,
    required this.isArabic,
    required this.onChanged,
    this.allowTrial = false,
    this.templates = const [],
  });

  bool get _isTyping => draft.isTrial || draft.isTyped || templates.isEmpty;

  void _update(void Function() change) {
    change();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _trainerPicker(),
        if (allowTrial) _trialSwitch(),
        if (!draft.isTrial && templates.isNotEmpty) ...[const SizedBox(height: 12), _packagePicker()],
        if (_isTyping) ...[const SizedBox(height: 12), TypedSaleFields(draft: draft, isArabic: isArabic, onChanged: onChanged)],
        if (draft.isPaid) ...[const SizedBox(height: 12), SalePaymentFields(draft: draft, isArabic: isArabic, onChanged: onChanged)],
      ],
    );
  }

  Widget _trainerPicker() => DropdownButtonFormField<String>(
        key: const ValueKey('assign-trainer'),
        // Never hand the dropdown a value missing from its items (Flutter asserts).
        initialValue: trainers.any((t) => t.id == draft.trainerId) ? draft.trainerId : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: isArabic ? 'المدرب' : 'Coach'),
        hint: Text(isArabic ? 'اختر المدرب' : 'Pick a coach'),
        items: [
          for (final t in trainers)
            DropdownMenuItem(value: t.id, child: Text('${t.firstName} ${t.lastName}'.trim(), overflow: TextOverflow.ellipsis)),
        ],
        validator: (v) => v == null ? (isArabic ? 'اختر المدرب' : 'Pick a coach') : null,
        onChanged: (v) => _update(() => draft.trainerId = v),
      );

  static const _another = 'another';

  String? get _pickedPackage => draft.isTyped ? _another : templates.where((t) => t.id == draft.template?.id).firstOrNull?.id;

  Widget _packagePicker() => DropdownButtonFormField<String>(
        key: const ValueKey('assign-template'),
        initialValue: _pickedPackage,
        isExpanded: true,
        decoration: InputDecoration(labelText: isArabic ? 'الباقة' : 'Package'),
        hint: Text(isArabic ? 'اختر الباقة' : 'Pick a package'),
        items: [
          for (final t in templates)
            DropdownMenuItem(value: t.id, child: Text(templateLine(t, isArabic: isArabic), overflow: TextOverflow.ellipsis)),
          DropdownMenuItem(value: _another, child: Text(anotherSizeText(isArabic))),
        ],
        validator: (v) => v == null ? (isArabic ? 'اختر الباقة' : 'Pick a package') : null,
        onChanged: (v) => _update(() {
          final picked = templates.where((t) => t.id == v).firstOrNull;
          picked == null ? draft.pickTyped() : draft.pickTemplate(picked);
        }),
      );

  Widget _trialSwitch() => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: draft.isTrial,
          title: Text(isArabic ? 'حصص تجريبية مجانية' : 'Free trial'),
          subtitle: Text(isArabic ? 'من 1 إلى 20 حصة، مرة واحدة لكل عضو' : '1–20 sessions, once per trainee'),
          onChanged: (v) => _update(() => v ? draft.pickTrial() : draft.isTrial = false),
        ),
      );
}

/// What was picked in a sale that was refused, and why: the window opens on both.
typedef FirstTry = ({AssignTrainerDraft picked, String reason});

/// The "Assign Trainer" dialog, for a member whose first sale did not go through. Returns true when a package was created.
///
/// The dialog sends the sale itself and stays open, busy, until the server answers, so the
/// desk cannot start a second sale while the first is on its way. [guard] carries what is
/// known about an earlier attempt for the same member (Add Member passes its own).
Future<bool> showAssignTrainerDialog(
  BuildContext context,
  WidgetRef ref, {
  required String memberId,
  PackageSaleGuard? guard,
  FirstTry? firstTry,
}) async {
  final isArabic = Localizations.localeOf(context).languageCode == 'ar';
  final messenger = ScaffoldMessenger.of(context);
  final List<UserModel> trainers;
  try {
    trainers = assignableTrainers(await ref.read(trainersProvider.future));
  } catch (e) {
    // Not "no coaches": the list did not load.
    messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e, isArabic: isArabic))));
    return false;
  }
  if (!context.mounted) return false;
  if (trainers.isEmpty) {
    messenger.showSnackBar(SnackBar(content: Text(noCoachesText(isArabic))));
    return false;
  }

  final dialog = _AssignTrainerDialog(
    memberId: memberId,
    trainers: trainers,
    templates: ref.read(packageTemplatesProvider).valueOrNull?.where((t) => t.isActive).toList() ?? const [],
    allowTrial: ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptTrialSessions),
    firstTry: firstTry,
    guard: guard ?? memberSaleGuard(ref.read(apiClientProvider), memberId),
  );
  // The dialog answers with what to tell the desk; null when cancelled.
  final done = await showDialog<String>(context: context, builder: (_) => dialog);
  if (done == null) return false;
  messenger.showSnackBar(SnackBar(content: Text(done)));
  return true;
}

/// What the desk is told after the dialog. When it was an earlier try that got saved, the
/// sessions picked now were not sold: say so instead of "assigned".
String _assignedText(SaleOutcome outcome, {required bool isTrial, required bool isArabic}) {
  if (outcome == SaleOutcome.savedByEarlierTry) return saleDoneText(outcome, isArabic: isArabic);
  if (isTrial) return isArabic ? 'تم تعيين الحصص التجريبية' : 'Free trial assigned';
  return isArabic ? 'تم التعيين' : 'Trainer assigned';
}

/// Shown when the gym has no approved coach to assign.
String noCoachesText(bool isArabic) =>
    isArabic ? 'لا يوجد مدربون معتمدون. أضف مدربًا أولاً.' : 'No approved coaches yet. Add a coach first.';

class _AssignTrainerDialog extends ConsumerStatefulWidget {
  final String memberId;
  final List<UserModel> trainers;
  final List<SessionPackageTemplateModel> templates;
  final bool allowTrial;
  final PackageSaleGuard guard;
  final FirstTry? firstTry;

  const _AssignTrainerDialog({
    required this.memberId,
    required this.trainers,
    required this.templates,
    required this.allowTrial,
    required this.guard,
    this.firstTry,
  });

  @override
  ConsumerState<_AssignTrainerDialog> createState() => _AssignTrainerDialogState();
}

class _AssignTrainerDialogState extends ConsumerState<_AssignTrainerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _draft = AssignTrainerDraft();
  bool _busy = false;
  late String? _error = widget.firstTry?.reason;

  @override
  void initState() {
    super.initState();
    if (widget.firstTry case final first?) _draft.copyFrom(first.picked);
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _assign() async {
    if (_busy || !_formKey.currentState!.validateInView()) return;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    if (_draft.isGift && !await confirmGift(context)) return;
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final outcome = await widget.guard.sell(() => quickAssignSale(ref, _draft)(widget.memberId));
      if (mounted) Navigator.of(context).pop(_assignedText(outcome, isTrial: _draft.isTrial, isArabic: isArabic));
    } catch (e) {
      if (mounted) setState(() => _error = staffErrorText(e, isArabic: isArabic));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final error = _error;
    // Not closable while the sale is on its way: its answer would have nowhere to land.
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(isArabic ? 'تعيين مدرب' : 'Assign Trainer'),
        content: Form(
          key: _formKey,
          child: SingleChildScrollView(
            // Room for the first field's name, which sits on its upper edge.
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AssignTrainerFields(
                  draft: _draft,
                  trainers: widget.trainers,
                  templates: widget.templates,
                  isArabic: isArabic,
                  allowTrial: widget.allowTrial,
                  // The reason was about what was picked before.
                  onChanged: () => setState(() => _error = null),
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error, key: const ValueKey('assign-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            key: const ValueKey('assign-confirm'),
            onPressed: _busy ? null : _assign,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(isArabic ? 'تعيين' : 'Assign'),
          ),
        ],
      ),
    );
  }
}
