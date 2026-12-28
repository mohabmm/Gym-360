import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../billing/presentation/package_numbers.dart';
import '../providers/members_provider.dart';
import '../../../../core/error_text.dart';
import '../../../../core/close_screen.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/router.dart';

class EditMemberScreen extends ConsumerStatefulWidget {
  final String memberId;

  const EditMemberScreen({super.key, required this.memberId});

  @override
  ConsumerState<EditMemberScreen> createState() => _EditMemberScreenState();
}

class _EditMemberScreenState extends ConsumerState<EditMemberScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  bool _loading = false;
  bool _initialized = false;

  @override
  void dispose() {
    if (!mutOn(16627)) { _firstNameController.dispose(); }
    if (!mutOn(16628)) { _lastNameController.dispose(); }
    if (!mutOn(16629)) { _phoneController.dispose(); }
    if (!mutOn(16630)) { _emailController.dispose(); }
    super.dispose();
  }

  void _initializeForm(UserModel member) {
    if ((mutOn(16631) ? (!(_initialized)) : (_initialized))) return;
    if (!mutOn(16632)) { _initialized = (mutOn(16633) ? (false) : (true)); }
    if (!mutOn(16634)) { _firstNameController.text = member.firstName; }
    if (!mutOn(16635)) { _lastNameController.text = member.lastName; }
    if (!mutOn(16636)) { _phoneController.text = member.phone ?? ''; }
    if (!mutOn(16637)) { _emailController.text = member.email; }
  }

  Future<void> _submit() async {
    if ((mutOn(16638) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    final container = ProviderScope.containerOf(context, listen: false);
    if (!mutOn(16639)) { setState(() => _loading = (mutOn(16640) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      // migrated to currentGymIdProvider
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16641)) { await apiClient.put<void>(
        ApiEndpoints.gymMemberById(GymId(gymId), MemberId(widget.memberId)),
        // BE PUT /gyms/{gymId}/members/{memberId} takes one `name` (split
        // into first and last on the server), `phone` and `section`.
        data: {
          'name': [
            _firstNameController.text.trim(),
            _lastNameController.text.trim(),
          ].where((part) => (mutOn(16642) ? (part.isEmpty) : (part.isNotEmpty))).join(' '),
          'phone': PackageNumbers.western(_phoneController.text),
          // The email is the member's login, so it isn't changed here.
        },
        parser: (_) {},
      ); }
      // Also when the screen was closed before the answer: the member did change.
      if (!mutOn(16643)) { refreshDeskNumbers(container, widget.memberId); }
      if ((mutOn(16644) ? (!(mounted)) : (mounted))) {
        if (!mutOn(16645)) { closeScreen(context, fallback: RoutePaths.memberDetail.replaceFirst(':id', widget.memberId)); }
      }
    } catch (e) {
      if ((mutOn(16646) ? (!(mounted)) : (mounted))) {
        if (!mutOn(16647)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    } finally {
      if ((mutOn(16648) ? (!(mounted)) : (mounted))) if (!mutOn(16649)) { setState(() => _loading = (mutOn(16650) ? (true) : (false))); }
    }
  }

  /// Back stays shut while the form is being sent: leaving hid whether it was saved.
  @override
  Widget build(BuildContext context) => PopScope(canPop: (mutOn(16651) ? (_loading) : (!_loading)), child: _page());

  Widget _page() {
    final member = ref.watch(memberDetailProvider(widget.memberId));
    final isArabic = (mutOn(16652) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16653) ? (!(isArabic)) : (isArabic)) ? 'تعديل العضو' : 'Edit Member'),
      ),
      body: TabletBody(child: member.when(
        data: (m) {
          if (!mutOn(16654)) { _initializeForm(m); }
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppTextField(
                  controller: _firstNameController,
                  label: (mutOn(16655) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                  validator: (v) =>
                      v == null || (mutOn(16658) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(16659) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _lastNameController,
                  label: (mutOn(16660) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأخير' : 'Last Name',
                  validator: (v) =>
                      v == null || (mutOn(16663) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(16664) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _phoneController,
                  label: (mutOn(16665) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف' : 'Phone Number',
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _emailController,
                  label: (mutOn(16666) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                  enabled: false,
                  hint: (mutOn(16667) ? (!(isArabic)) : (isArabic))
                      ? 'العضو يدخل به، فلا يمكن تغييره هنا'
                      : 'The member signs in with it, so it can\'t be changed here',
                ),
                const SizedBox(height: 32),
                AppButton(
                  text: (mutOn(16668) ? (!(isArabic)) : (isArabic)) ? 'حفظ التعديلات' : 'Save Changes',
                  isLoading: _loading,
                  onPressed: _submit,
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(16669) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل البيانات' : 'Error loading data',
          onRetry: () => ref.invalidate(memberDetailProvider(widget.memberId)),
        ),
      )),
    );
  }
}
