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
    if (!mutOn(16202)) { _firstNameController.dispose(); }
    if (!mutOn(16203)) { _lastNameController.dispose(); }
    if (!mutOn(16204)) { _phoneController.dispose(); }
    if (!mutOn(16205)) { _emailController.dispose(); }
    super.dispose();
  }

  void _initializeForm(UserModel member) {
    if ((mutOn(16206) ? (!(_initialized)) : (_initialized))) return;
    if (!mutOn(16207)) { _initialized = (mutOn(16208) ? (false) : (true)); }
    if (!mutOn(16209)) { _firstNameController.text = member.firstName; }
    if (!mutOn(16210)) { _lastNameController.text = member.lastName; }
    if (!mutOn(16211)) { _phoneController.text = member.phone ?? ''; }
    if (!mutOn(16212)) { _emailController.text = member.email; }
  }

  Future<void> _submit() async {
    if ((mutOn(16213) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    final container = ProviderScope.containerOf(context, listen: false);
    if (!mutOn(16214)) { setState(() => _loading = (mutOn(16215) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      // migrated to currentGymIdProvider
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16216)) { await apiClient.put<void>(
        ApiEndpoints.gymMemberById(GymId(gymId), MemberId(widget.memberId)),
        // BE PUT /gyms/{gymId}/members/{memberId} takes one `name` (split
        // into first and last on the server), `phone` and `section`.
        data: {
          'name': [
            _firstNameController.text.trim(),
            _lastNameController.text.trim(),
          ].where((part) => (mutOn(16217) ? (part.isEmpty) : (part.isNotEmpty))).join(' '),
          'phone': PackageNumbers.western(_phoneController.text),
          // The email is the member's login, so it isn't changed here.
        },
        parser: (_) {},
      ); }
      // Also when the screen was closed before the answer: the member did change.
      if (!mutOn(16218)) { refreshDeskNumbers(container, widget.memberId); }
      if ((mutOn(16219) ? (!(mounted)) : (mounted))) {
        if (!mutOn(16220)) { closeScreen(context, fallback: RoutePaths.memberDetail.replaceFirst(':id', widget.memberId)); }
      }
    } catch (e) {
      if ((mutOn(16221) ? (!(mounted)) : (mounted))) {
        if (!mutOn(16222)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    } finally {
      if ((mutOn(16223) ? (!(mounted)) : (mounted))) if (!mutOn(16224)) { setState(() => _loading = (mutOn(16225) ? (true) : (false))); }
    }
  }

  /// Back stays shut while the form is being sent: leaving hid whether it was saved.
  @override
  Widget build(BuildContext context) => PopScope(canPop: (mutOn(16226) ? (_loading) : (!_loading)), child: _page());

  Widget _page() {
    final member = ref.watch(memberDetailProvider(widget.memberId));
    final isArabic = (mutOn(16227) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16228) ? (!(isArabic)) : (isArabic)) ? 'تعديل العضو' : 'Edit Member'),
      ),
      body: TabletBody(child: member.when(
        data: (m) {
          if (!mutOn(16229)) { _initializeForm(m); }
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppTextField(
                  controller: _firstNameController,
                  label: (mutOn(16230) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                  validator: (v) =>
                      v == null || (mutOn(16233) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(16234) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _lastNameController,
                  label: (mutOn(16235) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأخير' : 'Last Name',
                  validator: (v) =>
                      v == null || (mutOn(16238) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(16239) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _phoneController,
                  label: (mutOn(16240) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف' : 'Phone Number',
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _emailController,
                  label: (mutOn(16241) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                  enabled: false,
                  hint: (mutOn(16242) ? (!(isArabic)) : (isArabic))
                      ? 'العضو يدخل به، فلا يمكن تغييره هنا'
                      : 'The member signs in with it, so it can\'t be changed here',
                ),
                const SizedBox(height: 32),
                AppButton(
                  text: (mutOn(16243) ? (!(isArabic)) : (isArabic)) ? 'حفظ التعديلات' : 'Save Changes',
                  isLoading: _loading,
                  onPressed: _submit,
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(16244) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل البيانات' : 'Error loading data',
          onRetry: () => ref.invalidate(memberDetailProvider(widget.memberId)),
        ),
      )),
    );
  }
}
