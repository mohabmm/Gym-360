import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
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
    if (!mutOn(15952)) { _firstNameController.dispose(); }
    if (!mutOn(15953)) { _lastNameController.dispose(); }
    if (!mutOn(15954)) { _phoneController.dispose(); }
    if (!mutOn(15955)) { _emailController.dispose(); }
    super.dispose();
  }

  void _initializeForm(UserModel member) {
    if ((mutOn(15956) ? (!(_initialized)) : (_initialized))) return;
    if (!mutOn(15957)) { _initialized = (mutOn(15958) ? (false) : (true)); }
    if (!mutOn(15959)) { _firstNameController.text = member.firstName; }
    if (!mutOn(15960)) { _lastNameController.text = member.lastName; }
    if (!mutOn(15961)) { _phoneController.text = member.phone ?? ''; }
    if (!mutOn(15962)) { _emailController.text = member.email ?? ''; }
  }

  Future<void> _submit() async {
    if ((mutOn(15963) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    final container = ProviderScope.containerOf(context, listen: false);
    if (!mutOn(15964)) { setState(() => _loading = (mutOn(15965) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      // migrated to currentGymIdProvider
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(15966)) { await apiClient.put<void>(
        ApiEndpoints.gymMemberById(GymId(gymId), MemberId(widget.memberId)),
        // BE PUT /gyms/{gymId}/members/{memberId} takes one `name` (split
        // into first and last on the server), `phone` and `section`.
        data: {
          'name': [
            _firstNameController.text.trim(),
            _lastNameController.text.trim(),
          ].where((part) => (mutOn(15967) ? (part.isEmpty) : (part.isNotEmpty))).join(' '),
          'phone': _phoneController.text.trim(),
          // The email is the member's login, so it isn't changed here.
        },
        parser: (_) {},
      ); }
      // Also when the screen was closed before the answer: the member did change.
      if (!mutOn(15968)) { refreshDeskNumbers(container, widget.memberId); }
      if ((mutOn(15969) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15970)) { closeScreen(context, fallback: RoutePaths.memberDetail.replaceFirst(':id', widget.memberId)); }
      }
    } catch (e) {
      if ((mutOn(15971) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15972)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    } finally {
      if ((mutOn(15973) ? (!(mounted)) : (mounted))) if (!mutOn(15974)) { setState(() => _loading = (mutOn(15975) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final member = ref.watch(memberDetailProvider(widget.memberId));
    final isArabic = (mutOn(15976) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15977) ? (!(isArabic)) : (isArabic)) ? 'تعديل العضو' : 'Edit Member'),
      ),
      body: TabletBody(child: member.when(
        data: (m) {
          if (!mutOn(15978)) { _initializeForm(m); }
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppTextField(
                  controller: _firstNameController,
                  label: (mutOn(15979) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                  validator: (v) =>
                      v == null || (mutOn(15982) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(15983) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _lastNameController,
                  label: (mutOn(15984) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأخير' : 'Last Name',
                  validator: (v) =>
                      v == null || (mutOn(15987) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(15988) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _phoneController,
                  label: (mutOn(15989) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف' : 'Phone Number',
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _emailController,
                  label: (mutOn(15990) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                  enabled: false,
                  hint: (mutOn(15991) ? (!(isArabic)) : (isArabic))
                      ? 'العضو يدخل به، فلا يمكن تغييره هنا'
                      : 'The member signs in with it, so it can\'t be changed here',
                ),
                const SizedBox(height: 32),
                AppButton(
                  text: (mutOn(15992) ? (!(isArabic)) : (isArabic)) ? 'حفظ التعديلات' : 'Save Changes',
                  isLoading: _loading,
                  onPressed: _submit,
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(15993) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل البيانات' : 'Error loading data',
          onRetry: () => ref.invalidate(memberDetailProvider(widget.memberId)),
        ),
      )),
    );
  }
}
