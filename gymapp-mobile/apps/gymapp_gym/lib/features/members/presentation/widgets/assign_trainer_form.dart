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

  bool contains(int? count) => count != null && (mutOn(16068) ? (count > min) : mutOn(16069) ? (count < min) : (count >= min)) && count <= max;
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
      return (mutOn(16074) ? (const {'pending', 'pending_approval', 'rejected'}.contains(status)) : (!const {'pending', 'pending_approval', 'rejected'}.contains(status)));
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

  bool get isPaid => (mutOn(16075) ? (!isTrial || (totalPrice ?? 0) > 0) : ((mutOn(16076) ? (isTrial) : (!isTrial)) && (mutOn(16077) ? ((totalPrice ?? 0) >= 0) : mutOn(16078) ? ((totalPrice ?? 0) <= 0) : (((mutOn(16079) ? ((0)) : (totalPrice ?? (mutOn(16080) ? (1) : (0))))) > (mutOn(16081) ? (1) : (0))))));

  void dispose() {
    if (!mutOn(16082)) { sessions.dispose(); }
    if (!mutOn(16083)) { price.dispose(); }
  }
}

/// Validation for the session count: trial 1–20, otherwise 1–100.
String? validateSessionCount(String? value, {required bool isTrial, required bool isArabic}) {
  final range = (mutOn(16084) ? (!(isTrial)) : (isTrial)) ? kTrialSessionRange : kAssignSessionRange;
  if ((mutOn(16085) ? (!(range.contains(PackageNumbers.sessions(value ?? '')))) : (range.contains(PackageNumbers.sessions((mutOn(16086) ? (('')) : (value ?? ''))))))) return null;
  return (mutOn(16087) ? (!(isArabic)) : (isArabic)) ? 'أدخل عددًا من ${(mutOn(16088) ? (range.max) : (range.min))} إلى ${(mutOn(16089) ? (range.min) : (range.max))}' : 'Enter a number from ${(mutOn(16090) ? (range.max) : (range.min))} to ${(mutOn(16091) ? (range.min) : (range.max))}';
}

/// Validation for the optional total price: blank means free.
String? validatePrice(String? value, {required bool isArabic}) {
  final text = (mutOn(16092) ? (('')) : (value?.trim() ?? ''));
  if ((mutOn(16093) ? (!(text.isEmpty)) : mutOn(16094) ? (text.isNotEmpty) : (text.isEmpty))) return null;
  final price = PackageNumbers.price(text);
  return price == null || (mutOn(16097) ? (price <= 0) : mutOn(16098) ? (price >= 0) : (price < (mutOn(16099) ? (1) : (0)))) ? ((mutOn(16100) ? (!(isArabic)) : (isArabic)) ? 'سعر غير صالح' : 'Invalid price') : null;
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
      if ((mutOn(16101) ? (!(draft.isTrial)) : (draft.isTrial))) 'isTrial': (mutOn(16102) ? (false) : (true)),
      if ((mutOn(16103) ? (!(draft.isPaid)) : (draft.isPaid))) 'totalPrice': draft.totalPrice,
      if ((mutOn(16104) ? (!(draft.isPaid)) : (draft.isPaid))) 'paymentMethod': draft.paymentMethod,
    };

/// Creates the member's package with the chosen coach (the only way a member gets sessions).
Future<void> submitQuickAssign(WidgetRef ref, {required String memberId, required AssignTrainerDraft draft}) async {
  final assignedBy = ref.read(authProvider).valueOrNull?.user?.id;
  if (assignedBy == null) {
    throw const ApiException(message: 'No active session.', errorCode: 'NO_SESSION');
  }
  await ref.read(apiClientProvider).post<void>(
        ApiEndpoints.quickAssignPackage,
        data: quickAssignPayload(
          (gymId: ref.read(currentGymIdProvider), memberId: memberId, assignedBy: assignedBy),
          draft,
        ),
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
      mainAxisSize: (mutOn(16110) ? (MainAxisSize.max) : (MainAxisSize.min)),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _trainerPicker(),
        if ((mutOn(16111) ? (!(allowTrial)) : (allowTrial))) _trialSwitch(),
        const SizedBox(height: 12),
        _sessionsField(),
        if ((mutOn(16112) ? (draft.isTrial) : (!draft.isTrial))) ..._priceFields(),
      ],
    );
  }

  Widget _trainerPicker() => DropdownButtonFormField<String>(
        key: const ValueKey('assign-trainer'),
        // Never hand the dropdown a value missing from its items (Flutter asserts).
        initialValue: (mutOn(16113) ? (!(trainers.any((t) => t.id == draft.trainerId))) : mutOn(16114) ? (trainers.every((t) => t.id == draft.trainerId)) : (trainers.any((t) => (mutOn(16115) ? (t.id != draft.trainerId) : (t.id == draft.trainerId))))) ? draft.trainerId : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: (mutOn(16116) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Coach'),
        hint: Text((mutOn(16117) ? (!(isArabic)) : (isArabic)) ? 'اختر المدرب' : 'Pick a coach'),
        items: [
          for (final t in trainers)
            DropdownMenuItem(value: t.id, child: Text('${t.firstName} ${t.lastName}'.trim(), overflow: TextOverflow.ellipsis)),
        ],
        validator: (v) => v == null ? ((mutOn(16119) ? (!(isArabic)) : (isArabic)) ? 'اختر المدرب' : 'Pick a coach') : null,
        onChanged: (v) => _update(() => draft.trainerId = v),
      );

  Widget _trialSwitch() => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: draft.isTrial,
          title: Text((mutOn(16120) ? (!(isArabic)) : (isArabic)) ? 'حصص تجريبية مجانية' : 'Free trial'),
          subtitle: Text((mutOn(16121) ? (!(isArabic)) : (isArabic)) ? 'من 1 إلى 20 حصة، مرة واحدة لكل متدرب' : '1–20 sessions, once per trainee'),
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
          labelText: (mutOn(16122) ? (!(isArabic)) : (isArabic)) ? 'عدد الحصص' : 'Number of sessions',
          hintText: (mutOn(16123) ? (!(draft.isTrial)) : (draft.isTrial))
              ? ((mutOn(16124) ? (!(isArabic)) : (isArabic)) ? 'من 1 إلى 20' : '1 to 20')
              : ((mutOn(16125) ? (!(isArabic)) : (isArabic)) ? 'من ١ إلى ١٠٠' : '1 to 100'),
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
            labelText: (mutOn(16126) ? (!(isArabic)) : (isArabic)) ? 'السعر الإجمالي (ج.م)' : 'Total price (EGP)',
            hintText: (mutOn(16127) ? (!(isArabic)) : (isArabic)) ? 'اتركه فارغًا لحصص مجانية' : 'Leave blank for free sessions',
          ),
          validator: (v) => validatePrice(v, isArabic: isArabic),
          onChanged: (_) => onChanged(),
        ),
        if ((mutOn(16128) ? (!(draft.isPaid)) : (draft.isPaid))) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: draft.paymentMethod,
            isExpanded: true,
            decoration: InputDecoration(labelText: (mutOn(16129) ? (!(isArabic)) : (isArabic)) ? 'طريقة الدفع' : 'Payment method'),
            items: [
              for (final MapEntry(key: method, value: (ar, en)) in kAssignPaymentMethods.entries)
                DropdownMenuItem(value: method, child: Text((mutOn(16130) ? (!(isArabic)) : (isArabic)) ? ar : en)),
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
  final isArabic = (mutOn(16131) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
  final trainers = assignableTrainers(
    await ref.read(trainersProvider.future).catchError((_) => <UserModel>[]),
  );
  if ((mutOn(16132) ? (context.mounted) : (!context.mounted))) return (mutOn(16133) ? (true) : (false));
  final messenger = ScaffoldMessenger.of(context);
  if ((mutOn(16134) ? (!(trainers.isEmpty)) : mutOn(16135) ? (trainers.isNotEmpty) : (trainers.isEmpty))) {
    if (!mutOn(16136)) { messenger.showSnackBar(SnackBar(content: Text(noCoachesText(isArabic)))); }
    return (mutOn(16137) ? (true) : (false));
  }

  final dialog = _AssignTrainerDialog(
    memberId: memberId,
    trainers: trainers,
    allowTrial: ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptTrialSessions),
    guard: (mutOn(16138) ? ((memberSaleGuard(ref, memberId))) : (guard ?? memberSaleGuard(ref, memberId))),
  );
  // The dialog answers with what to tell the desk; null when cancelled.
  final done = await showDialog<String>(context: context, builder: (_) => dialog);
  if (done == null) return (mutOn(16140) ? (true) : (false));
  if (!mutOn(16141)) { messenger.showSnackBar(SnackBar(content: Text(done))); }
  return (mutOn(16142) ? (false) : (true));
}

/// What the desk is told after the dialog. When it was an earlier try that got saved, the
/// sessions picked now were not sold: say so instead of "assigned".
String _assignedText(SaleOutcome outcome, {required bool isTrial, required bool isArabic}) {
  if ((mutOn(16143) ? (outcome != SaleOutcome.savedByEarlierTry) : (outcome == SaleOutcome.savedByEarlierTry))) return saleDoneText(outcome, isArabic: isArabic);
  if ((mutOn(16144) ? (!(isTrial)) : (isTrial))) return (mutOn(16145) ? (!(isArabic)) : (isArabic)) ? 'تم تعيين الحصص التجريبية' : 'Free trial assigned';
  return (mutOn(16146) ? (!(isArabic)) : (isArabic)) ? 'تم التعيين' : 'Trainer assigned';
}

/// Shown when the gym has no approved coach to assign.
String noCoachesText(bool isArabic) =>
    (mutOn(16147) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد مدربون معتمدون. أضف مدربًا أولاً.' : 'No approved coaches yet. Add a coach first.';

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
    if (!mutOn(16148)) { _draft.dispose(); }
    super.dispose();
  }

  Future<void> _assign() async {
    if ((mutOn(16149) ? (_busy && !_formKey.currentState!.validate()) : (_busy || (mutOn(16150) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))))) return;
    final isArabic = (mutOn(16151) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (!mutOn(16152)) { setState(() {
      if (!mutOn(16153)) { _busy = (mutOn(16154) ? (false) : (true)); }
      if (!mutOn(16155)) { _error = null; }
    }); }
    try {
      final outcome = await widget.guard.sell(() => submitQuickAssign(ref, memberId: widget.memberId, draft: _draft));
      if ((mutOn(16156) ? (!(mounted)) : (mounted))) if (!mutOn(16157)) { Navigator.of(context).pop(_assignedText(outcome, isTrial: _draft.isTrial, isArabic: isArabic)); }
    } catch (e) {
      if ((mutOn(16158) ? (!(mounted)) : (mounted))) if (!mutOn(16159)) { setState(() => _error = staffErrorText(e, isArabic: isArabic)); }
    } finally {
      if ((mutOn(16160) ? (!(mounted)) : (mounted))) if (!mutOn(16161)) { setState(() => _busy = (mutOn(16162) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(16163) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final error = _error;
    // Not closable while the sale is on its way: its answer would have nowhere to land.
    return PopScope(
      canPop: (mutOn(16164) ? (_busy) : (!_busy)),
      child: AlertDialog(
        title: Text((mutOn(16165) ? (!(isArabic)) : (isArabic)) ? 'تعيين مدرب' : 'Assign Trainer'),
        content: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: (mutOn(16166) ? (MainAxisSize.max) : (MainAxisSize.min)),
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
            onPressed: (mutOn(16168) ? (!(_busy)) : (_busy)) ? null : () => Navigator.of(context).pop(),
            child: Text((mutOn(16169) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            key: const ValueKey('assign-confirm'),
            onPressed: (mutOn(16170) ? (!(_busy)) : (_busy)) ? null : _assign,
            child: (mutOn(16171) ? (!(_busy)) : (_busy))
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text((mutOn(16172) ? (!(isArabic)) : (isArabic)) ? 'تعيين' : 'Assign'),
          ),
        ],
      ),
    );
  }
}
