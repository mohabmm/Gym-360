import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../billing/data/package_sale_guard.dart';
import '../../../billing/presentation/widgets/assign_package_sections.dart' show saleDoneText;
import '../../../billing/presentation/package_numbers.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';

/// An inclusive range of session counts the desk may pick.
class SessionRange {
  final int min;
  final int max;
  const SessionRange(this.min, this.max);

  bool contains(int? count) => count != null && (mutOn(16828) ? (count > min) : mutOn(16829) ? (count < min) : (count >= min)) && count <= max;
}

/// Desk-chosen session counts: any number in this range (free or paid).
const SessionRange kAssignSessionRange = SessionRange(1, 100);

/// Free trial (pt.trial_sessions): 1–20 sessions, once per trainee.
const SessionRange kTrialSessionRange = SessionRange(1, 20);

/// Payment methods the backend accepts (wallets/InstaPay are 'Online'), with (Arabic, English) labels.
const Map<String, (String, String)> kAssignPaymentMethods = {
  'Cash': ('نقدي', 'Cash'),
  'Card': ('بطاقة', 'Card'),
  'BankTransfer': ('تحويل بنكي', 'Bank Transfer'),
  'Online': ('محفظة الكترونية / انستاباي', 'Mobile wallet / InstaPay'),
};

/// Trainers the desk can assign: everyone except pending or rejected sign-ups.
/// The backend sends the request status as `Pending` / `Approved` / `Rejected`.
List<UserModel> assignableTrainers(List<UserModel> trainers) => trainers.where((t) {
      final status = (t.status ?? '').toLowerCase();
      return (mutOn(16834) ? (const {'pending', 'pending_approval', 'rejected'}.contains(status)) : (!const {'pending', 'pending_approval', 'rejected'}.contains(status)));
    }).toList();

/// What the desk picked: coach, session count, optional price, and trial mode.
class AssignTrainerDraft {
  String? trainerId;
  bool isTrial = false;
  String paymentMethod = 'Cash';
  final TextEditingController sessions = TextEditingController();
  final TextEditingController price = TextEditingController();

  /// Arabic-Indic digits (١٢) count too: that is what an Arabic keyboard types.
  int? get sessionCount => PackageNumbers.sessions(sessions.text);

  /// Null when blank (free) or not a number.
  double? get totalPrice => PackageNumbers.price(price.text);

  bool get isPaid => (mutOn(16835) ? (!isTrial || (totalPrice ?? 0) > 0) : ((mutOn(16836) ? (isTrial) : (!isTrial)) && (mutOn(16837) ? ((totalPrice ?? 0) >= 0) : mutOn(16838) ? ((totalPrice ?? 0) <= 0) : (((mutOn(16839) ? ((0)) : (totalPrice ?? (mutOn(16840) ? (1) : (0))))) > (mutOn(16841) ? (1) : (0))))));

  void dispose() {
    if (!mutOn(16842)) { sessions.dispose(); }
    if (!mutOn(16843)) { price.dispose(); }
  }
}

/// Validation for the session count: trial 1–20, otherwise 1–100.
String? validateSessionCount(String? value, {required bool isTrial, required bool isArabic}) {
  final range = (mutOn(16844) ? (!(isTrial)) : (isTrial)) ? kTrialSessionRange : kAssignSessionRange;
  if ((mutOn(16845) ? (!(range.contains(PackageNumbers.sessions(value ?? '')))) : (range.contains(PackageNumbers.sessions((mutOn(16846) ? (('')) : (value ?? ''))))))) return null;
  return (mutOn(16847) ? (!(isArabic)) : (isArabic)) ? 'أدخل عددًا من ${(mutOn(16848) ? (range.max) : (range.min))} إلى ${(mutOn(16849) ? (range.min) : (range.max))}' : 'Enter a number from ${(mutOn(16850) ? (range.max) : (range.min))} to ${(mutOn(16851) ? (range.min) : (range.max))}';
}

/// Validation for the optional total price: blank means free.
String? validatePrice(String? value, {required bool isArabic}) {
  final text = (mutOn(16852) ? (('')) : (value?.trim() ?? ''));
  if ((mutOn(16853) ? (!(text.isEmpty)) : mutOn(16854) ? (text.isNotEmpty) : (text.isEmpty))) return null;
  final price = PackageNumbers.price(text);
  return price == null || (mutOn(16857) ? (price <= 0) : mutOn(16858) ? (price >= 0) : (price < (mutOn(16859) ? (1) : (0)))) ? ((mutOn(16860) ? (!(isArabic)) : (isArabic)) ? 'سعر غير صالح' : 'Invalid price') : null;
}

/// Who the package is for, in which gym, and which desk user assigns it.
typedef QuickAssignTarget = ({String gymId, String memberId, String assignedBy});

/// Body for POST /billing/packages/quick-assign.
Map<String, dynamic> quickAssignPayload(QuickAssignTarget target, AssignTrainerDraft draft) => {
      'gymId': target.gymId,
      'trainerId': draft.trainerId,
      'memberId': target.memberId,
      'sessionCount': draft.sessionCount,
      'assignedBy': target.assignedBy,
      if ((mutOn(16861) ? (!(draft.isTrial)) : (draft.isTrial))) 'isTrial': (mutOn(16862) ? (false) : (true)),
      if ((mutOn(16863) ? (!(draft.isPaid)) : (draft.isPaid))) 'totalPrice': draft.totalPrice,
      if ((mutOn(16864) ? (!(draft.isPaid)) : (draft.isPaid))) 'paymentMethod': draft.paymentMethod,
    };

/// Sells what the desk picked to the member with the given id.
typedef QuickAssignSale = Future<void> Function(String memberId);

/// The sale in [draft] (the only way a member gets sessions), read from the form now: Add
/// Member sends it after the member is created, when the page may already be closed.
QuickAssignSale quickAssignSale(WidgetRef ref, AssignTrainerDraft draft) {
  final assignedBy = ref.read(authProvider).valueOrNull?.user?.id;
  if (assignedBy == null) {
    throw const ApiException(message: 'No active session.', errorCode: 'NO_SESSION');
  }
  final api = ref.read(apiClientProvider);
  final picked = quickAssignPayload(
    (gymId: ref.read(currentGymIdProvider), memberId: '', assignedBy: assignedBy),
    draft,
  );
  return (memberId) => api.post<void>(
        ApiEndpoints.quickAssignPackage,
        data: {...picked, 'memberId': memberId},
        parser: (_) {},
      );
}

/// Coach picker, session count, and optional price/payment fields. Place inside a [Form].
class AssignTrainerFields extends StatelessWidget {
  final AssignTrainerDraft draft;
  final List<UserModel> trainers;
  final bool isArabic;
  final bool allowTrial;
  final VoidCallback onChanged;

  const AssignTrainerFields({
    super.key,
    required this.draft,
    required this.trainers,
    required this.isArabic,
    required this.onChanged,
    this.allowTrial = false,
  });

  void _update(void Function() change) {
    change();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: (mutOn(16869) ? (MainAxisSize.max) : (MainAxisSize.min)),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _trainerPicker(),
        if ((mutOn(16870) ? (!(allowTrial)) : (allowTrial))) _trialSwitch(),
        const SizedBox(height: 12),
        _sessionsField(),
        if ((mutOn(16871) ? (draft.isTrial) : (!draft.isTrial))) ..._priceFields(),
      ],
    );
  }

  Widget _trainerPicker() => DropdownButtonFormField<String>(
        key: const ValueKey('assign-trainer'),
        // Never hand the dropdown a value missing from its items (Flutter asserts).
        initialValue: (mutOn(16872) ? (!(trainers.any((t) => t.id == draft.trainerId))) : mutOn(16873) ? (trainers.every((t) => t.id == draft.trainerId)) : (trainers.any((t) => (mutOn(16874) ? (t.id != draft.trainerId) : (t.id == draft.trainerId))))) ? draft.trainerId : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: (mutOn(16875) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Coach'),
        hint: Text((mutOn(16876) ? (!(isArabic)) : (isArabic)) ? 'اختر المدرب' : 'Pick a coach'),
        items: [
          for (final t in trainers)
            DropdownMenuItem(value: t.id, child: Text('${t.firstName} ${t.lastName}'.trim(), overflow: TextOverflow.ellipsis)),
        ],
        validator: (v) => v == null ? ((mutOn(16878) ? (!(isArabic)) : (isArabic)) ? 'اختر المدرب' : 'Pick a coach') : null,
        onChanged: (v) => _update(() => draft.trainerId = v),
      );

  Widget _trialSwitch() => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: draft.isTrial,
          title: Text((mutOn(16879) ? (!(isArabic)) : (isArabic)) ? 'حصص تجريبية مجانية' : 'Free trial'),
          subtitle: Text((mutOn(16880) ? (!(isArabic)) : (isArabic)) ? 'من 1 إلى 20 حصة، مرة واحدة لكل متدرب' : '1–20 sessions, once per trainee'),
          onChanged: (v) => _update(() => draft.isTrial = v),
        ),
      );

  Widget _sessionsField() => TextFormField(
        key: const ValueKey('assign-sessions'),
        controller: draft.sessions,
        keyboardType: TextInputType.number,
        // Western or Arabic-Indic digits (digitsOnly would drop ١٢ as it is typed).
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩]'))],
        decoration: InputDecoration(
          labelText: (mutOn(16881) ? (!(isArabic)) : (isArabic)) ? 'عدد الحصص' : 'Number of sessions',
          hintText: (mutOn(16882) ? (!(draft.isTrial)) : (draft.isTrial))
              ? ((mutOn(16883) ? (!(isArabic)) : (isArabic)) ? 'من 1 إلى 20' : '1 to 20')
              : ((mutOn(16884) ? (!(isArabic)) : (isArabic)) ? 'من ١ إلى ١٠٠' : '1 to 100'),
        ),
        validator: (v) => validateSessionCount(v, isTrial: draft.isTrial, isArabic: isArabic),
      );

  List<Widget> _priceFields() => [
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('assign-price'),
          controller: draft.price,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: (mutOn(16885) ? (!(isArabic)) : (isArabic)) ? 'السعر الإجمالي (ج.م)' : 'Total price (EGP)',
            hintText: (mutOn(16886) ? (!(isArabic)) : (isArabic)) ? 'اتركه فارغًا لحصص مجانية' : 'Leave blank for free sessions',
          ),
          validator: (v) => validatePrice(v, isArabic: isArabic),
          onChanged: (_) => onChanged(),
        ),
        if ((mutOn(16887) ? (!(draft.isPaid)) : (draft.isPaid))) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: draft.paymentMethod,
            isExpanded: true,
            decoration: InputDecoration(labelText: (mutOn(16888) ? (!(isArabic)) : (isArabic)) ? 'طريقة الدفع' : 'Payment method'),
            items: [
              for (final MapEntry(key: method, value: (ar, en)) in kAssignPaymentMethods.entries)
                DropdownMenuItem(value: method, child: Text((mutOn(16889) ? (!(isArabic)) : (isArabic)) ? ar : en)),
            ],
            onChanged: (v) => _update(() => draft.paymentMethod = v ?? 'Cash'),
          ),
        ],
      ];
}

/// The member-profile "Assign Trainer" dialog. Returns true when a package was created.
///
/// The dialog sends the sale itself and stays open, busy, until the server answers, so the
/// desk cannot start a second sale while the first is on its way. [guard] carries what is
/// known about an earlier attempt for the same member (Add Member passes its own).
Future<bool> showAssignTrainerDialog(
  BuildContext context,
  WidgetRef ref, {
  required String memberId,
  PackageSaleGuard? guard,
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
    allowTrial: ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptTrialSessions),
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
  if ((mutOn(16905) ? (outcome != SaleOutcome.savedByEarlierTry) : (outcome == SaleOutcome.savedByEarlierTry))) return saleDoneText(outcome, isArabic: isArabic);
  if ((mutOn(16906) ? (!(isTrial)) : (isTrial))) return (mutOn(16907) ? (!(isArabic)) : (isArabic)) ? 'تم تعيين الحصص التجريبية' : 'Free trial assigned';
  return (mutOn(16908) ? (!(isArabic)) : (isArabic)) ? 'تم التعيين' : 'Trainer assigned';
}

/// Shown when the gym has no approved coach to assign.
String noCoachesText(bool isArabic) =>
    (mutOn(16909) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد مدربون معتمدون. أضف مدربًا أولاً.' : 'No approved coaches yet. Add a coach first.';

class _AssignTrainerDialog extends ConsumerStatefulWidget {
  final String memberId;
  final List<UserModel> trainers;
  final bool allowTrial;
  final PackageSaleGuard guard;

  const _AssignTrainerDialog({
    required this.memberId,
    required this.trainers,
    required this.allowTrial,
    required this.guard,
  });

  @override
  ConsumerState<_AssignTrainerDialog> createState() => _AssignTrainerDialogState();
}

class _AssignTrainerDialogState extends ConsumerState<_AssignTrainerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _draft = AssignTrainerDraft();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    if (!mutOn(16910)) { _draft.dispose(); }
    super.dispose();
  }

  Future<void> _assign() async {
    if ((mutOn(16911) ? (_busy && !_formKey.currentState!.validate()) : (_busy || (mutOn(16912) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))))) return;
    final isArabic = (mutOn(16913) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (!mutOn(16914)) { setState(() {
      if (!mutOn(16915)) { _busy = (mutOn(16916) ? (false) : (true)); }
      if (!mutOn(16917)) { _error = null; }
    }); }
    try {
      final outcome = await widget.guard.sell(() => quickAssignSale(ref, _draft)(widget.memberId));
      if ((mutOn(16918) ? (!(mounted)) : (mounted))) if (!mutOn(16919)) { Navigator.of(context).pop(_assignedText(outcome, isTrial: _draft.isTrial, isArabic: isArabic)); }
    } catch (e) {
      if ((mutOn(16920) ? (!(mounted)) : (mounted))) if (!mutOn(16921)) { setState(() => _error = staffErrorText(e, isArabic: isArabic)); }
    } finally {
      if ((mutOn(16922) ? (!(mounted)) : (mounted))) if (!mutOn(16923)) { setState(() => _busy = (mutOn(16924) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(16925) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final error = _error;
    // Not closable while the sale is on its way: its answer would have nowhere to land.
    return PopScope(
      canPop: (mutOn(16926) ? (_busy) : (!_busy)),
      child: AlertDialog(
        title: Text((mutOn(16927) ? (!(isArabic)) : (isArabic)) ? 'تعيين مدرب' : 'Assign Trainer'),
        content: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: (mutOn(16928) ? (MainAxisSize.max) : (MainAxisSize.min)),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AssignTrainerFields(
                  draft: _draft,
                  trainers: widget.trainers,
                  isArabic: isArabic,
                  allowTrial: widget.allowTrial,
                  onChanged: () => setState(() {}),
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
            onPressed: (mutOn(16930) ? (!(_busy)) : (_busy)) ? null : () => Navigator.of(context).pop(),
            child: Text((mutOn(16931) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            key: const ValueKey('assign-confirm'),
            onPressed: (mutOn(16932) ? (!(_busy)) : (_busy)) ? null : _assign,
            child: (mutOn(16933) ? (!(_busy)) : (_busy))
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text((mutOn(16934) ? (!(isArabic)) : (isArabic)) ? 'تعيين' : 'Assign'),
          ),
        ],
      ),
    );
  }
}
