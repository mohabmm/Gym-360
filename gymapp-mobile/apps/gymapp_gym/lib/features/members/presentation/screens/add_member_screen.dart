import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/close_screen.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/error_text.dart';
import '../../../../core/first_login.dart';
import '../../../../core/providers.dart';
import '../../../../core/permissions.dart';
import '../../../../core/router.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';
import '../../../trainers/presentation/screens/add_trainer_screen.dart';
import '../../../billing/data/package_sale_guard.dart';
import '../../../billing/presentation/package_numbers.dart';
import '../../../billing/presentation/providers/billing_provider.dart';
import '../../../billing/presentation/widgets/sale_fields.dart';
import '../widgets/assign_trainer_form.dart';
import '../widgets/deleted_account.dart';

/// What the desk reads when the member was added after the page was closed, so there is no
/// page left to show the login details or the assign dialog on.
String memberAddedText(String name, {required bool withSessions, required bool isArabic}) {
  if (withSessions) {
    return isArabic
        ? 'تمت إضافة $name مع المدرب والحصص. اديله كلمة مرور من صفحته.'
        : '$name was added with their coach and sessions. Give them a password from their page.';
  }
  return isArabic
      ? 'تمت إضافة $name، لكن المدرب والحصص ممكن ما اتسجلوش. بص على صفحة العضو الأول، وضيف اللي ناقص، واديله كلمة مرور من هناك.'
      : '$name was added, but the coach and sessions may not be saved. Check their page first, then add what is missing. Give them a password from there too.';
}

/// The member just created or linked: their user id and what the desk hands them.
typedef _AddedMember = ({String id, FirstLogin login});

/// The desk adds a member and, in the same step, assigns their coach and number of
/// sessions. A member has no sessions in the member app until this assignment exists.
class AddMemberScreen extends ConsumerStatefulWidget {
  /// What is known already: a member who deleted their account and is back.
  final NewMemberStart? start;

  const AddMemberScreen({super.key, this.start});

  @override
  ConsumerState<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends ConsumerState<AddMemberScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _firstNameController = TextEditingController(text: widget.start?.firstName);
  late final _lastNameController = TextEditingController(text: widget.start?.lastName);
  late final _phoneController = TextEditingController(text: widget.start?.phone);
  late final _emailController = TextEditingController(text: widget.start?.email);
  final _nationalIdController = TextEditingController();
  final _assignment = AssignTrainerDraft();
  bool _loading = false;

  /// The phone of a member this form asked for without getting an answer: the server may have made them.
  String? _unanswered;

  /// Kept from the open page: adding a member goes on after the page is closed, when the
  /// page's own `ref` and `context` throw.
  late ProviderContainer _desk;
  late ScaffoldMessengerState _messenger;
  late bool _isArabic;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _desk = ProviderScope.containerOf(context);
    _messenger = ScaffoldMessenger.of(context);
    _isArabic = Localizations.localeOf(context).languageCode == 'ar';
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _nationalIdController.dispose();
    _assignment.dispose();
    super.dispose();
  }

  void _showError(Object e) => _tell(staffErrorText(e, isArabic: _isArabic));

  void _tell(String text) => _messenger.showSnackBar(SnackBar(content: Text(text)));

  /// Brings the first box that is missing something into view: it may be below what the phone shows.
  bool _isComplete() {
    final wrong = _formKey.currentState!.validateGranularly();
    if (wrong.isEmpty) return true;
    Scrollable.ensureVisible(wrong.first.context, alignment: 0.5, duration: const Duration(milliseconds: 250));
    return false;
  }

  Future<void> _submit() async {
    if (!_isComplete()) return;
    if (_assignment.isGift && !await confirmGift(context)) return;
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final sell = quickAssignSale(ref, _assignment);
      final member = await _createOrLinkMember();
      if (member != null) await _assignCoach(member, sell);
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Opens Add Trainer; when a coach is created, refreshes the list and selects them.
  Future<void> _addCoach() async {
    final trainerId = await pushAddTrainer(context);
    if (trainerId == null || !mounted) return;
    ref.invalidate(trainersProvider);
    setState(() => _assignment.trainerId = trainerId);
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
      if (saleOutcomeUnknown(e)) _unanswered = phone;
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
      login: FirstLogin(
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
      if (nationalId.isNotEmpty) 'nationalId': nationalId,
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
    refreshDeskNumbers(_desk, memberId);
    // One guard for the first try and the dialog after it: when the first try was saved
    // although its answer never came, the dialog must not sell the same sessions again.
    final guard = memberSaleGuard(_desk.read(apiClientProvider), memberId);
    var assignedAtOnce = true;
    var assigned = true;
    try {
      await guard.sell(() => sell(memberId));
    } catch (e) {
      assignedAtOnce = false;
      assigned = await _assignAgain(e, memberId, guard);
    }
    refreshDeskNumbers(_desk, memberId);
    if (!mounted) {
      _tell(memberAddedText(member.login.name, withSessions: assigned, isArabic: _isArabic));
      return;
    }
    if (member.login.reason == LoginReason.addedUnanswered) {
      // Nobody saw their first password: the page that opens has the button for a new one.
      _tell(memberAddedText(member.login.name, withSessions: assigned, isArabic: _isArabic));
      context.pushReplacement('/members/$memberId');
      return;
    }
    await showFirstLoginDialog(context, member.login);
    if (!mounted) return;
    if (assignedAtOnce) {
      closeScreen(context, fallback: RoutePaths.members);
    } else {
      context.pushReplacement('/members/$memberId');
    }
  }

  /// The assign dialog after the first try failed with [error]. True when it sold the sessions.
  Future<bool> _assignAgain(Object error, String memberId, PackageSaleGuard guard) async {
    if (!mounted) return false;
    final reason = staffErrorText(error, isArabic: _isArabic);
    return showAssignTrainerDialog(context, ref,
        memberId: memberId, guard: guard, firstTry: (picked: _assignment, reason: reason));
  }

  String? _signInEmailOf(Map<String, dynamic> answer) {
    final email = answer['email']?.toString() ?? '';
    return email.isEmpty ? null : email;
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
    if (!mounted) return null;

    final name = '${match['firstName'] ?? ''} ${match['lastName'] ?? ''}'.trim();
    if (match['isAlreadyMemberOfThisGym'] == true) return _alreadyHere(match, name, phone);

    if (await _confirmLink(name, match['email']) != true) return null;
    // Answers with the member number the gym gave them, their full name and the email they sign in
    // with; the lookup hides most of it until they are this gym's member.
    final linked = await apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.identityStaffLinkExisting,
      data: {'phone': phone},
      parser: (data) => data is Map ? Map<String, dynamic>.from(data) : const <String, dynamic>{},
    );
    final userId = match['userId'] as String?;
    if (userId == null) return null;
    return (
      id: userId,
      login: FirstLogin(
        name: '${linked['firstName'] ?? match['firstName'] ?? ''} ${linked['lastName'] ?? match['lastName'] ?? ''}'.trim(),
        memberNumber: linked['memberNumber'] as String?,
        email: _signInEmailOf(linked) ?? _signInEmailOf(match) ?? _emailController.text.trim(),
        phone: phone,
        reason: LoginReason.linkedExisting,
      ),
    );
  }

  /// Somebody of this gym has the phone. When this very form made them a moment ago and the answer was
  /// lost, it goes on where it stopped: their coach, sessions and money are still in it. Anybody else is
  /// a member from before, and the desk is offered their page to sell from.
  Future<_AddedMember?> _alreadyHere(Map<String, dynamic> match, String name, String phone) async {
    final id = match['userId'] as String?;
    if (id == null) {
      _tell(_isArabic ? '$name عضو بالفعل في هذا الجيم' : '$name is already a member of this gym');
      return null;
    }
    if (_unanswered == phone) {
      return (
        id: id,
        login: FirstLogin(name: name, email: _emailController.text.trim(), phone: phone, reason: LoginReason.addedUnanswered),
      );
    }
    if (await _askToOpen(name) == true && mounted) context.pushReplacement('/members/$id');
    return null;
  }

  Future<bool?> _askToOpen(String name) => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(_isArabic ? 'عضو بالفعل' : 'Already a member'),
          content: Text(_isArabic
              ? 'الرقم ده متسجل باسم $name في الجيم. افتح صفحته علشان تبيع باقة.'
              : 'This phone belongs to $name, a member of this gym. Open their page to sell a package.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_isArabic ? 'رجوع' : 'Back')),
            FilledButton(
              key: const ValueKey('open-member'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_isArabic ? 'افتح الصفحة' : 'Open the page'),
            ),
          ],
        ),
      );

  Future<bool?> _confirmLink(String name, Object? email) {
    final isArabic = _isArabic;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isArabic ? 'عضو موجود' : 'Existing member'),
        content: Text(isArabic
            ? 'يوجد عضو مسجل بهذا الرقم: $name (${email ?? ''}). إضافته إلى الجيم؟'
            : 'A member with this phone already exists: $name (${email ?? ''}). Add them to your gym?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isArabic ? 'إضافة' : 'Add'),
          ),
        ],
      ),
    );
  }

  /// Back stays shut while a member is being added: leaving hid their login details and
  /// whether the coach and sessions were assigned.
  @override
  Widget build(BuildContext context) => PopScope(canPop: !_loading, child: _page());

  Widget _page() {
    final isArabic = _isArabic;
    final trainersAsync = ref.watch(trainersProvider);
    final trainers = assignableTrainers(trainersAsync.valueOrNull ?? const <UserModel>[]);
    final canSubmit = trainersAsync.hasValue && trainers.isNotEmpty;
    final canAddCoach =
        ref.watch(authProvider).valueOrNull?.hasPermission(StaffPermission.addTrainer) ?? false;
    // pt.trial_sessions: a walk-in can start on a free trial, same as "Assign Trainer".
    final templates = [...?ref.watch(packageTemplatesProvider).valueOrNull?.where((t) => t.isActive)];
    final allowTrial = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptTrialSessions);

    return Scaffold(
      appBar: AppBar(title: Text(isArabic ? 'إضافة عضو' : 'Add Member')),
      body: TabletBody(child: Column(
        children: [
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Said before the form is filled: without a coach nobody can be added.
                  if (trainersAsync.hasValue && trainers.isEmpty) ...[
                    NoCoaches(isArabic: isArabic, onAddCoach: canAddCoach ? _addCoach : null),
                    const SizedBox(height: 24),
                  ],
                  ..._memberFields(isArabic),
                  if (trainersAsync.isLoading || trainersAsync.hasError || trainers.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _CoachSection(
                      trainersAsync: trainersAsync,
                      trainers: trainers,
                      templates: templates,
                      draft: _assignment,
                      isArabic: isArabic,
                      allowTrial: allowTrial,
                      onChanged: () => setState(() {}),
                      onRetry: () => ref.invalidate(trainersProvider),
                      onAddCoach: canAddCoach ? _addCoach : null,
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Above the iPhone home bar and the Android gesture bar.
          SafeArea(
            top: false,
            minimum: const EdgeInsets.all(16),
            child: AppButton(
              text: isArabic ? 'إضافة العضو' : 'Add Member',
              isLoading: _loading,
              onPressed: canSubmit ? _submit : null,
            ),
          ),
        ],
      )),
    );
  }

  String? _required(String? v) => v == null || v.trim().isEmpty ? (_isArabic ? 'مطلوب' : 'Required') : null;

  // Required: members sign in to the Member app with their email.
  String? _email(String? v) {
    final missing = _required(v);
    if (missing != null) return missing;
    if (RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v!.trim())) return null;
    return _isArabic ? 'بريد إلكتروني غير صالح' : 'Invalid email address';
  }

  String? _optionalNationalId(String? v) {
    // An Arabic keyboard types ٢٩٨…: digits all the same.
    final t = PackageNumbers.western(v ?? '');
    if (t.isEmpty || RegExp(r'^\d{14}$').hasMatch(t)) return null;
    return _isArabic ? 'يجب أن يكون 14 رقمًا' : 'Must be 14 digits';
  }

  List<Widget> _memberFields(bool isArabic) => [
        AppTextField(
          controller: _firstNameController,
          label: isArabic ? 'الاسم الأول' : 'First Name',
          validator: _required,
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: _lastNameController,
          label: isArabic ? 'الاسم الأخير' : 'Last Name',
          validator: _required,
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: _phoneController,
          label: isArabic ? 'رقم الهاتف' : 'Phone Number',
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          validator: _required,
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: _emailController,
          label: isArabic ? 'البريد الإلكتروني (للدخول)' : 'Email (used to sign in)',
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
          validator: _email,
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: _nationalIdController,
          label: isArabic ? 'الرقم القومي (اختياري)' : 'National ID (optional)',
          keyboardType: TextInputType.number,
          validator: _optionalNationalId,
        ),
        const SizedBox(height: 12),
        Text(
          firstPasswordHint(isArabic: isArabic),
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
  final List<SessionPackageTemplateModel> templates;
  final AssignTrainerDraft draft;
  final bool isArabic;
  final bool allowTrial;
  final VoidCallback onChanged;
  final VoidCallback onRetry;
  final VoidCallback? onAddCoach;

  const _CoachSection({
    required this.trainersAsync,
    required this.trainers,
    required this.templates,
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
          isArabic ? 'المدرب والحصص' : 'Coach and sessions',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _body(),
      ],
    );
  }

  Widget _body() {
    if (trainersAsync.isLoading) return const Center(child: CircularProgressIndicator());
    if (trainersAsync.hasError) {
      return AppErrorWidget(
        message: isArabic ? 'تعذر تحميل المدربين' : 'Could not load coaches',
        onRetry: onRetry,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Re-keyed when the roster changes so a just-added coach shows as selected.
        KeyedSubtree(
          key: ValueKey([...trainers.map((t) => t.id), ...templates.map((t) => t.id)].join(',')),
          child: AssignTrainerFields(
            draft: draft,
            trainers: trainers,
            templates: templates,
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
              label: Text(isArabic ? 'مدرب جديد' : 'New coach'),
            ),
          ),
      ],
    );
  }
}

/// Why nobody can be added yet, with the way to add the first coach for whoever may.
class NoCoaches extends StatelessWidget {
  final bool isArabic;
  final VoidCallback? onAddCoach;

  const NoCoaches({super.key, required this.isArabic, this.onAddCoach});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(noCoachesText(isArabic), style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (onAddCoach != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onAddCoach,
            icon: const Icon(Icons.person_add_alt_1),
            label: Text(isArabic ? 'إضافة مدرب' : 'Add coach'),
          ),
        ],
      ]);
}
