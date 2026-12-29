import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';
import 'package_numbers.dart';

/// An inclusive range of session counts the desk may pick.
class SessionRange {
  final int min;
  final int max;
  const SessionRange(this.min, this.max);

  bool contains(int? count) => count != null && count >= min && count <= max;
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
      return !const {'pending', 'pending_approval', 'rejected'}.contains(status);
    }).toList();

/// What the desk sells: the coach, a package of the gym's list or a typed number of sessions and
/// price, or a free trial; and what of the price was received now.
class AssignTrainerDraft {
  String? trainerId;

  /// The package picked from the gym's list; null when the sessions and price are typed.
  SessionPackageTemplateModel? template;

  /// "Another number and price" was picked instead of a package of the list.
  bool isTyped = false;
  bool isTrial = false;

  /// Null: the member has not paid yet.
  String? paymentMethod = 'Cash';

  /// Only a part of the price was received: the amount in [received].
  bool isPart = false;
  final TextEditingController sessions = TextEditingController();
  final TextEditingController price = TextEditingController();
  final TextEditingController received = TextEditingController();

  /// Arabic-Indic digits (١٢) count too: that is what an Arabic keyboard types.
  int? get sessionCount => template?.sessionCount ?? PackageNumbers.sessions(sessions.text);

  /// Null when blank (free) or not a number.
  double? get totalPrice => template?.totalPrice ?? PackageNumbers.price(price.text);

  bool get isPaid => !isTrial && (totalPrice ?? 0) > 0;

  /// Sessions with no price that are not the free trial: asked about once, an empty price is easily forgotten.
  bool get isGift => !isTrial && !isPaid;

  /// The part of the price received now; null when all of it was, or none.
  double? get partReceived => isPaid && paymentMethod != null && isPart ? PackageNumbers.price(received.text) : null;

  void pickTemplate(SessionPackageTemplateModel picked) => _pick(template: picked);
  void pickTyped() => _pick(typed: true);
  void pickTrial() => _pick(trial: true);

  void _pick({SessionPackageTemplateModel? template, bool typed = false, bool trial = false}) {
    this.template = template;
    isTyped = typed;
    isTrial = trial;
  }

  /// Takes over what was picked in [other], for a second try in another window.
  void copyFrom(AssignTrainerDraft other) {
    trainerId = other.trainerId;
    _pick(template: other.template, typed: other.isTyped, trial: other.isTrial);
    paymentMethod = other.paymentMethod;
    isPart = other.isPart;
    sessions.text = other.sessions.text;
    price.text = other.price.text;
    received.text = other.received.text;
  }

  void dispose() {
    sessions.dispose();
    price.dispose();
    received.dispose();
  }
}

/// Validation for the session count: trial 1–20, otherwise 1–100.
String? validateSessionCount(String? value, {required bool isTrial, required bool isArabic}) {
  final range = isTrial ? kTrialSessionRange : kAssignSessionRange;
  if (range.contains(PackageNumbers.sessions(value ?? ''))) return null;
  return isArabic ? 'أدخل عددًا من ${range.min} إلى ${range.max}' : 'Enter a number from ${range.min} to ${range.max}';
}

/// Validation for the optional total price: blank means free.
String? validatePrice(String? value, {required bool isArabic}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null;
  final price = PackageNumbers.price(text);
  return price == null || price < 0 ? (isArabic ? 'سعر غير صالح' : 'Invalid price') : null;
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
      if (draft.isTrial) 'isTrial': true,
      if (draft.isPaid) 'totalPrice': draft.totalPrice,
      ..._moneyPayload(draft),
    };

/// Body for POST /billing/packages/assign: a package of the gym's own list.
Map<String, dynamic> templateSalePayload(QuickAssignTarget target, AssignTrainerDraft draft) => {
      'gymId': target.gymId,
      'memberId': target.memberId,
      'trainerId': draft.trainerId,
      'templateId': draft.template?.id,
      ..._moneyPayload(draft),
    };

/// How it was paid, or that the money is still to come; nothing for free sessions.
Map<String, dynamic> _moneyPayload(AssignTrainerDraft draft) => {
      if (draft.isPaid)
        if (draft.paymentMethod case final method?) 'paymentMethod': method else 'notPaidYet': true,
      if (draft.partReceived case final part?) 'paidAmount': part,
    };

/// Sells what the desk picked to the member with the given id.
typedef QuickAssignSale = Future<void> Function(String memberId);

/// The sale in [draft] (the only way a member gets sessions), read from the form now: Add
/// Member sends it after the member is created, when the page may already be closed.
QuickAssignSale quickAssignSale(WidgetRef ref, AssignTrainerDraft draft) {
  final assignedBy = ref.read(authProvider).valueOrNull?.user?.id ?? '';
  final fromList = draft.template != null && !draft.isTrial;
  if (assignedBy.isEmpty && !fromList) {
    throw const ApiException(message: 'No active session.', errorCode: 'NO_SESSION');
  }
  final api = ref.read(apiClientProvider);
  final target = (gymId: ref.read(currentGymIdProvider), memberId: '', assignedBy: assignedBy);
  final picked = fromList ? templateSalePayload(target, draft) : quickAssignPayload(target, draft);
  return (memberId) => api.post<void>(
        fromList ? ApiEndpoints.assignPackage : ApiEndpoints.quickAssignPackage,
        data: {...picked, 'memberId': memberId},
        parser: (_) {},
      );
}
