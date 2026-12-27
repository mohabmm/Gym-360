import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/close_screen.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/permissions.dart';
import '../../../../core/router.dart';
import '../../../../core/staff_created_account.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';
import '../../../trainers/presentation/screens/add_trainer_screen.dart';
import '../../../billing/data/package_sale_guard.dart';
import '../../../billing/presentation/package_numbers.dart';
import '../widgets/assign_trainer_form.dart';
import '../widgets/member_added_dialog.dart';

/// The member just created or linked: their user id and what the desk hands them.
typedef _AddedMember = ({String id, NewMemberLogin login});

/// The desk adds a member and, in the same step, assigns their coach and number of
/// sessions. A member has no sessions in the member app until this assignment exists.
class AddMemberScreen extends ConsumerStatefulWidget {
  const AddMemberScreen({super.key});

  @override
  ConsumerState<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends ConsumerState<AddMemberScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _nationalIdController = TextEditingController();
  final _assignment = AssignTrainerDraft();
  bool _loading = false;

  /// Kept from the open page: adding a member goes on after the page is closed, when the
  /// page's own `ref` and `context` throw.
  late ProviderContainer _desk;
  late ScaffoldMessengerState _messenger;
  late bool _isArabic;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!mutOn(16099)) { _desk = ProviderScope.containerOf(context); }
    if (!mutOn(16100)) { _messenger = ScaffoldMessenger.of(context); }
    if (!mutOn(16101)) { _isArabic = (mutOn(16102) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')); }
  }

  @override
  void dispose() {
    if (!mutOn(16103)) { _firstNameController.dispose(); }
    if (!mutOn(16104)) { _lastNameController.dispose(); }
    if (!mutOn(16105)) { _phoneController.dispose(); }
    if (!mutOn(16106)) { _emailController.dispose(); }
    if (!mutOn(16107)) { _nationalIdController.dispose(); }
    if (!mutOn(16108)) { _assignment.dispose(); }
    super.dispose();
  }

  void _showError(Object e) => _tell(staffErrorText(e, isArabic: _isArabic));

  void _tell(String text) => _messenger.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _submit() async {
    if ((mutOn(16109) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if (!mutOn(16110)) { setState(() => _loading = (mutOn(16111) ? (false) : (true))); }
    try {
      final sell = quickAssignSale(ref, _assignment);
      final member = await _createOrLinkMember();
      if (member != null) if (!mutOn(16113)) { await _assignCoach(member, sell); }
    } catch (e) {
      if (!mutOn(16114)) { _showError(e); }
    } finally {
      if ((mutOn(16115) ? (!(mounted)) : (mounted))) if (!mutOn(16116)) { setState(() => _loading = (mutOn(16117) ? (true) : (false))); }
    }
  }

  /// Opens Add Trainer; when a coach is created, refreshes the list and selects them.
  Future<void> _addCoach() async {
    final trainerId = await pushAddTrainer(context);
    if ((mutOn(16118) ? (trainerId == null && !mounted) : (trainerId == null || (mutOn(16120) ? (mounted) : (!mounted))))) return;
    if (!mutOn(16121)) { ref.invalidate(trainersProvider); }
    if (!mutOn(16122)) { setState(() => _assignment.trainerId = trainerId); }
  }

  /// Creates the member (or re-links an existing one). Null when staff cancelled.
  Future<_AddedMember?> _createOrLinkMember() async {
    final apiClient = _desk.read(apiClientProvider);
    final phone = PackageNumbers.western(_phoneController.text);
    final Map<String, dynamic> created;
    try {
      created = await apiClient.post<Map<String, dynamic>>(
        ApiEndpoints.identityStaffCreateUser,
        data: _newMemberBody(phone),
        parser: (data) => data as Map<String, dynamic>,
      );
    } on ApiException catch (e) {
      // 409 User.Phone.AlreadyExists = the phone belongs to an existing member.
      // Offer to re-link them to this gym instead of creating a duplicate
      // (matches staff web). Other 409s (email taken, number reserved for
      // another role) can't be resolved by a phone lookup: show their message.
      // With the page closed there is nobody to ask, so that message is shown too.
      if (mounted && _phoneIsTaken(e)) {
        return _offerLinkExisting(phone);
      }
      rethrow;
    }

    final userId = created['userId'] as String;
    // staff-create already links the new user to the caller's gym and answers with
    // the member number. Only link explicitly when it did not.
    if (created['memberNumber'] == null) {
      await apiClient.post<void>(
        ApiEndpoints.gymMembers(GymId(_desk.read(currentGymIdProvider))),
        data: {'userId': userId},
        parser: (_) {},
      );
    }
    return (
      id: userId,
      login: NewMemberLogin(
        name: '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}'.trim(),
        memberNumber: created['memberNumber'] as String?,
        email: _emailController.text.trim(),
        phone: phone,
        // As the API set it; never stored or logged by the app.
        initialPassword: created['initialPassword'] as String?,
      ),
    );
  }

  static bool _phoneIsTaken(ApiException e) => e.statusCode == 409 && e.errorCode == 'User.Phone.AlreadyExists';

  Map<String, dynamic> _newMemberBody(String phone) {
    final nationalId = PackageNumbers.western(_nationalIdController.text);
    return {
      'firstName': _firstNameController.text.trim(),
      'lastName': _lastNameController.text.trim(),
      'phone': phone,
      'email': _emailController.text.trim(),
      if ((mutOn(16131) ? (!(nationalId.isNotEmpty)) : mutOn(16132) ? (nationalId.isEmpty) : (nationalId.isNotEmpty))) 'nationalId': nationalId,
    };
  }

  /// Assigns the chosen coach and sessions. If that fails the member already exists, so
  /// staff get the assign dialog again and land on the member's profile — never a
  /// member silently left without a coach.
  ///
  /// Either way the desk then sees the member was added, with their login details to
  /// copy or send on WhatsApp.
  ///
  /// With the page closed the sale is still sent; a message says how it ended.
  Future<void> _assignCoach(_AddedMember member, QuickAssignSale sell) async {
    final memberId = member.id;
    if (!mutOn(16133)) { refreshDeskNumbers(_desk, memberId); }
    // One guard for the first try and the dialog after it: when the first try was saved
    // although its answer never came, the dialog must not sell the same sessions again.
    final guard = memberSaleGuard(_desk.read(apiClientProvider), memberId);
    var assignedAtOnce = (mutOn(16134) ? (false) : (true));
    var assigned = (mutOn(16135) ? (false) : (true));
    try {
      if (!mutOn(16136)) { await guard.sell(() => sell(memberId)); }
    } catch (e) {
      if (!mutOn(16137)) { assignedAtOnce = (mutOn(16138) ? (true) : (false)); }
      if (!mutOn(16139)) { assigned = await _assignAgain(e, memberId, guard); }
    }
    if (!mutOn(16140)) { refreshDeskNumbers(_desk, memberId); }
    if ((mutOn(16141) ? (mounted) : (!mounted))) {
      if (!mutOn(16142)) { _tell(memberAddedText(member.login.name, withSessions: assigned, isArabic: _isArabic)); }
      return;
    }
    if (!mutOn(16143)) { await showMemberAddedDialog(context, member.login); }
    if ((mutOn(16144) ? (mounted) : (!mounted))) return;
    if ((mutOn(16145) ? (!(assignedAtOnce)) : (assignedAtOnce))) {
      if (!mutOn(16146)) { closeScreen(context, fallback: RoutePaths.members); }
    } else {
      if (!mutOn(16147)) { context.pushReplacement('/members/$memberId'); }
    }
  }

  /// The assign dialog after the first try failed with [error]. True when it sold the sessions.
  Future<bool> _assignAgain(Object error, String memberId, PackageSaleGuard guard) async {
    if ((mutOn(16148) ? (mounted) : (!mounted))) return (mutOn(16149) ? (true) : (false));
    if (!mutOn(16150)) { _showError(error); }
    return showAssignTrainerDialog(context, ref, memberId: memberId, guard: guard);
  }

  /// Resolves the existing trainee behind a duplicate phone, asks staff to confirm,
  /// then re-links them to this gym via staff-link-existing (no duplicate created).
  /// Returns the member's user id once linked, or null when nothing was linked.
  Future<_AddedMember?> _offerLinkExisting(String phone) async {
    final apiClient = ref.read(apiClientProvider);
    final match = await apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.identityStaffLookupUser,
      queryParameters: {'phone': phone},
      parser: (data) => data as Map<String, dynamic>,
    );
    if ((mutOn(16151) ? (mounted) : (!mounted))) return null;

    final name = '${match['firstName'] ?? ''} ${match['lastName'] ?? ''}'.trim();
    if ((mutOn(16152) ? (match['isAlreadyMemberOfThisGym'] != true) : (match['isAlreadyMemberOfThisGym'] == (mutOn(16153) ? (false) : (true))))) {
      if (!mutOn(16154)) { _tell((mutOn(16155) ? (!(_isArabic)) : (_isArabic)) ? '$name عضو بالفعل في هذه الصالة' : '$name is already a member of this gym'); }
      return null;
    }

    if ((mutOn(16156) ? (await _confirmLink(name, match['email']) == true) : (await _confirmLink(name, match['email']) != (mutOn(16157) ? (false) : (true))))) return null;
    // Answers with the member number the gym gave them.
    final linked = await apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.identityStaffLinkExisting,
      data: {'phone': phone},
      parser: (data) => data is Map ? Map<String, dynamic>.from(data) : const <String, dynamic>{},
    );
    final userId = match['userId'] as String?;
    if (userId == null) return null;
    final email = match['email']?.toString() ?? '';
    return (
      id: userId,
      login: NewMemberLogin(
        name: name,
        memberNumber: linked['memberNumber'] as String?,
        email: (mutOn(16160) ? (!(email.isEmpty)) : mutOn(16161) ? (email.isNotEmpty) : (email.isEmpty)) ? _emailController.text.trim() : email,
        phone: phone,
        linkedExisting: true,
      ),
    );
  }

  Future<bool?> _confirmLink(String name, Object? email) {
    final isArabic = _isArabic;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(16162) ? (!(isArabic)) : (isArabic)) ? 'عضو موجود' : 'Existing member'),
        content: Text((mutOn(16163) ? (!(isArabic)) : (isArabic))
            ? 'يوجد عضو مسجل بهذا الرقم: $name (${email ?? ''}). إضافته إلى صالتك؟'
            : 'A member with this phone already exists: $name (${email ?? ''}). Add them to your gym?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(16164) ? (true) : (false))),
            child: Text((mutOn(16165) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(16166) ? (false) : (true))),
            child: Text((mutOn(16167) ? (!(isArabic)) : (isArabic)) ? 'إضافة' : 'Add'),
          ),
        ],
      ),
    );
  }

  /// Back stays shut while a member is being added: leaving hid their login details and
  /// whether the coach and sessions were assigned.
  @override
  Widget build(BuildContext context) => PopScope(canPop: (mutOn(16168) ? (_loading) : (!_loading)), child: _page());

  Widget _page() {
    final isArabic = _isArabic;
    final trainersAsync = ref.watch(trainersProvider);
    final trainers = assignableTrainers(trainersAsync.valueOrNull ?? const <UserModel>[]);
    final canSubmit = (mutOn(16169) ? (trainersAsync.hasValue || trainers.isNotEmpty) : (trainersAsync.hasValue && (mutOn(16170) ? (trainers.isEmpty) : (trainers.isNotEmpty))));
    final canAddCoach =
        ref.watch(authProvider).valueOrNull?.hasPermission(StaffPermission.addTrainer) ?? (mutOn(16171) ? (true) : (false));
    // pt.trial_sessions: a walk-in can start on a free trial, same as "Assign Trainer".
    final allowTrial = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptTrialSessions);

    return Scaffold(
      appBar: AppBar(title: Text((mutOn(16172) ? (!(isArabic)) : (isArabic)) ? 'إضافة عضو' : 'Add Member')),
      body: TabletBody(child: Column(
        children: [
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ..._memberFields(isArabic),
                  const SizedBox(height: 24),
                  _CoachSection(
                    trainersAsync: trainersAsync,
                    trainers: trainers,
                    draft: _assignment,
                    isArabic: isArabic,
                    allowTrial: allowTrial,
                    onChanged: () => setState(() {}),
                    onRetry: () => ref.invalidate(trainersProvider),
                    onAddCoach: (mutOn(16173) ? (!(canAddCoach)) : (canAddCoach)) ? _addCoach : null,
                  ),
                ],
              ),
            ),
          ),
          // Above the iPhone home bar and the Android gesture bar.
          SafeArea(
            top: false,
            minimum: const EdgeInsets.all(16),
            child: AppButton(
              text: (mutOn(16174) ? (!(isArabic)) : (isArabic)) ? 'إضافة العضو' : 'Add Member',
              isLoading: _loading,
              onPressed: (mutOn(16175) ? (!(canSubmit)) : (canSubmit)) ? _submit : null,
            ),
          ),
        ],
      )),
    );
  }

  String? _required(String? v) => v == null || (mutOn(16178) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(16179) ? (!(_isArabic)) : (_isArabic)) ? 'مطلوب' : 'Required') : null;

  // Required: members sign in to the Member app with their email.
  String? _email(String? v) {
    final missing = _required(v);
    if (missing != null) return missing;
    if ((mutOn(16181) ? (!(RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v!.trim()))) : (RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v!.trim())))) return null;
    return (mutOn(16182) ? (!(_isArabic)) : (_isArabic)) ? 'بريد إلكتروني غير صالح' : 'Invalid email address';
  }

  String? _optionalNationalId(String? v) {
    // An Arabic keyboard types ٢٩٨…: digits all the same.
    final t = PackageNumbers.western(v ?? '');
    if ((mutOn(16183) ? (t.isEmpty && RegExp(r'^\d{14}$').hasMatch(t)) : ((mutOn(16184) ? (t.isNotEmpty) : (t.isEmpty)) || RegExp(r'^\d{14}$').hasMatch(t)))) return null;
    return (mutOn(16185) ? (!(_isArabic)) : (_isArabic)) ? 'يجب أن يكون 14 رقمًا' : 'Must be 14 digits';
  }

  List<Widget> _memberFields(bool isArabic) => [
        AppTextField(
          controller: _firstNameController,
          label: (mutOn(16186) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
          validator: _required,
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: _lastNameController,
          label: (mutOn(16187) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأخير' : 'Last Name',
          validator: _required,
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: _phoneController,
          label: (mutOn(16188) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف' : 'Phone Number',
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          validator: _required,
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: _emailController,
          label: (mutOn(16189) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني (للدخول)' : 'Email (used to sign in)',
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
          validator: _email,
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: _nationalIdController,
          label: (mutOn(16190) ? (!(isArabic)) : (isArabic)) ? 'الرقم القومي (اختياري)' : 'National ID (optional)',
          keyboardType: TextInputType.number,
          validator: _optionalNationalId,
        ),
        const SizedBox(height: 12),
        Text(
          (mutOn(16191) ? (!(isArabic)) : (isArabic))
              ? 'كلمة المرور الأولى للعضو الجديد: $kStaffCreatedAccountPassword'
              : "A new member's first password: $kStaffCreatedAccountPassword",
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ];
}

/// "Coach and sessions" part of the form: required, so every new member starts with a
/// coach and a session count chosen by the desk. [onAddCoach] (null without permission)
/// lets the desk create a coach on the spot instead of hitting a dead end.
class _CoachSection extends StatelessWidget {
  final AsyncValue<List<UserModel>> trainersAsync;
  final List<UserModel> trainers;
  final AssignTrainerDraft draft;
  final bool isArabic;
  final bool allowTrial;
  final VoidCallback onChanged;
  final VoidCallback onRetry;
  final VoidCallback? onAddCoach;

  const _CoachSection({
    required this.trainersAsync,
    required this.trainers,
    required this.draft,
    required this.isArabic,
    required this.allowTrial,
    required this.onChanged,
    required this.onRetry,
    this.onAddCoach,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          (mutOn(16192) ? (!(isArabic)) : (isArabic)) ? 'المدرب والحصص' : 'Coach and sessions',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _body(theme),
      ],
    );
  }

  Widget _body(ThemeData theme) {
    if ((mutOn(16193) ? (!(trainersAsync.isLoading)) : (trainersAsync.isLoading))) return const Center(child: CircularProgressIndicator());
    if ((mutOn(16194) ? (!(trainersAsync.hasError)) : (trainersAsync.hasError))) {
      return AppErrorWidget(
        message: (mutOn(16195) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل المدربين' : 'Could not load coaches',
        onRetry: onRetry,
      );
    }
    if ((mutOn(16196) ? (!(trainers.isEmpty)) : mutOn(16197) ? (trainers.isNotEmpty) : (trainers.isEmpty))) return _noCoaches(theme);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Re-keyed when the roster changes so a just-added coach shows as selected.
        KeyedSubtree(
          key: ValueKey(trainers.map((t) => t.id).join(',')),
          child: AssignTrainerFields(
            draft: draft,
            trainers: trainers,
            isArabic: isArabic,
            allowTrial: allowTrial,
            onChanged: onChanged,
          ),
        ),
        if (onAddCoach != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: onAddCoach,
              icon: const Icon(Icons.person_add_alt_1, size: 18),
              label: Text((mutOn(16199) ? (!(isArabic)) : (isArabic)) ? 'مدرب جديد' : 'New coach'),
            ),
          ),
      ],
    );
  }

  Widget _noCoaches(ThemeData theme) {
    final message = Text(noCoachesText(isArabic), style: TextStyle(color: theme.colorScheme.error));
    if (onAddCoach == null) return message;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        message,
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onAddCoach,
          icon: const Icon(Icons.person_add_alt_1),
          label: Text((mutOn(16201) ? (!(isArabic)) : (isArabic)) ? 'إضافة مدرب' : 'Add coach'),
        ),
      ],
    );
  }
}
