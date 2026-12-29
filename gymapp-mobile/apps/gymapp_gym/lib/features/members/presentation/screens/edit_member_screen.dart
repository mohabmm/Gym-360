import 'package:flutter/material.dart';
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
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _initializeForm(UserModel member) {
    if (_initialized) return;
    _initialized = true;
    _firstNameController.text = member.firstName;
    _lastNameController.text = member.lastName;
    _phoneController.text = member.phone ?? '';
    _emailController.text = member.email;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validateInView()) return;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _loading = true);
    try {
      final apiClient = ref.read(apiClientProvider);
      // migrated to currentGymIdProvider
      final gymId = ref.read(currentGymIdProvider);
      await apiClient.put<void>(
        ApiEndpoints.gymMemberById(GymId(gymId), MemberId(widget.memberId)),
        // The two names as typed: joined into one, the server cut «أحمد محمد» + «علي» after
        // the first word. `name` stays for a server that does not know them yet.
        data: {
          'firstName': _firstNameController.text.trim(),
          'lastName': _lastNameController.text.trim(),
          'name': [
            _firstNameController.text.trim(),
            _lastNameController.text.trim(),
          ].where((part) => part.isNotEmpty).join(' '),
          'phone': PackageNumbers.western(_phoneController.text),
          // The email is the member's login, so it isn't changed here.
        },
        parser: (_) {},
      );
      // Also when the screen was closed before the answer: the member did change.
      refreshDeskNumbers(container, widget.memberId);
      if (mounted) {
        closeScreen(context, fallback: RoutePaths.memberDetail.replaceFirst(':id', widget.memberId));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(staffErrorText(e))));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Back stays shut while the form is being sent: leaving hid whether it was saved.
  @override
  Widget build(BuildContext context) => PopScope(canPop: !_loading, child: _page());

  Widget _page() {
    final member = ref.watch(memberDetailProvider(widget.memberId));
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'تعديل العضو' : 'Edit Member'),
      ),
      body: TabletBody(child: member.when(
        data: (m) {
          _initializeForm(m);
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppTextField(
                  controller: _firstNameController,
                  label: isArabic ? 'الاسم الأول' : 'First Name',
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? (isArabic ? 'مطلوب' : 'Required') : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _lastNameController,
                  label: isArabic ? 'الاسم الأخير' : 'Last Name',
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? (isArabic ? 'مطلوب' : 'Required') : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _phoneController,
                  label: isArabic ? 'رقم الهاتف' : 'Phone Number',
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _emailController,
                  label: isArabic ? 'البريد الإلكتروني' : 'Email',
                  enabled: false,
                  hint: isArabic
                      ? 'العضو يدخل به، فلا يمكن تغييره هنا'
                      : 'The member signs in with it, so it can\'t be changed here',
                ),
                const SizedBox(height: 32),
                AppButton(
                  text: isArabic ? 'حفظ التعديلات' : 'Save Changes',
                  isLoading: _loading,
                  onPressed: _submit,
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: isArabic ? 'خطأ في تحميل البيانات' : 'Error loading data',
          onRetry: () => ref.invalidate(memberDetailProvider(widget.memberId)),
        ),
      )),
    );
  }
}
