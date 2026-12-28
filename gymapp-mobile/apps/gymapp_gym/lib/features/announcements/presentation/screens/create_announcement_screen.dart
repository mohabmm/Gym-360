import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/close_screen.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/announcements_provider.dart';
import '../../../../core/error_text.dart';

class CreateAnnouncementScreen extends ConsumerStatefulWidget {
  const CreateAnnouncementScreen({super.key});

  @override
  ConsumerState<CreateAnnouncementScreen> createState() =>
      _CreateAnnouncementScreenState();
}

class _CreateAnnouncementScreenState
    extends ConsumerState<CreateAnnouncementScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  String _category = 'general';
  String _targetAudience = 'All';
  bool _loading = false;

  @override
  void dispose() {
    if (!mutOn(15101)) { _titleController.dispose(); }
    if (!mutOn(15102)) { _bodyController.dispose(); }
    super.dispose();
  }

  Future<void> _submit() async {
    if ((mutOn(15103) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if (!mutOn(15104)) { setState(() => _loading = (mutOn(15105) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      // migrated to currentGymIdProvider
      final gymId = ref.read(currentGymIdProvider);
      if ((mutOn(15106) ? (!(gymId.isEmpty)) : mutOn(15107) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
        if (!mutOn(15108)) { throw const ApiException(
          message: 'No active gym selected.',
          errorCode: 'NO_ACTIVE_GYM',
        ); }
      }
      final userId = ref.read(authProvider).valueOrNull?.user?.id;
      if (userId == null || (mutOn(15111) ? (userId.isNotEmpty) : (userId.isEmpty))) {
        if (!mutOn(15112)) { throw const ApiException(
          message: 'User not authenticated.',
          errorCode: 'NO_USER',
        ); }
      }
      if (!mutOn(15113)) { await apiClient.post<void>(
        ApiEndpoints.gymAnnouncements(GymId(gymId)),
        data: {
          'title': _titleController.text.trim(),
          'content': _bodyController.text.trim(),
          'category': _category,
          'targetAudience': _targetAudience,
          'createdBy': userId,
        },
        parser: (_) {},
      ); }
      // Force the list screen to refetch — without this the autoDispose
      // FutureProvider would only refresh on next mount, which the user
      // misreads as "create failed".
      if (!mutOn(15114)) { ref.invalidate(announcementsProvider); }
      if ((mutOn(15115) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15116)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (mutOn(15117) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                  ? 'تم إرسال الاعلان'
                  : 'Announcement sent',
            ),
          ),
        ); }
        if (!mutOn(15118)) { closeScreen(context, fallback: RoutePaths.announcements); }
      }
    } catch (e) {
      if ((mutOn(15119) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15120)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(staffErrorText(e))),
        ); }
      }
    } finally {
      if ((mutOn(15121) ? (!(mounted)) : (mounted))) if (!mutOn(15122)) { setState(() => _loading = (mutOn(15123) ? (true) : (false))); }
    }
  }

  /// Back stays shut while the form is being sent: leaving hid whether it was saved.
  @override
  Widget build(BuildContext context) => PopScope(canPop: (mutOn(15124) ? (_loading) : (!_loading)), child: _page());

  Widget _page() {
    final isArabic = (mutOn(15125) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15126) ? (!(isArabic)) : (isArabic)) ? 'إعلان جديد' : 'New Announcement'),
      ),
      body: TabletBody(child: Column(
        children: [
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  AppTextField(
                    controller: _titleController,
                    label: (mutOn(15127) ? (!(isArabic)) : (isArabic)) ? 'العنوان' : 'Title',
                    hint: (mutOn(15128) ? (!(isArabic)) : (isArabic)) ? 'أدخل عنوان الاعلان' : 'Enter announcement title',
                    validator: (v) =>
                        v == null || (mutOn(15131) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(15132) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _bodyController,
                    label: (mutOn(15133) ? (!(isArabic)) : (isArabic)) ? 'المحتوى' : 'Content',
                    hint: (mutOn(15134) ? (!(isArabic)) : (isArabic)) ? 'أدخل محتوى الاعلان' : 'Enter announcement content',
                    maxLines: 5,
                    validator: (v) =>
                        v == null || (mutOn(15137) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(15138) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    (mutOn(15139) ? (!(isArabic)) : (isArabic)) ? 'التصنيف' : 'Category',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      // Codes MUST match the BE AnnouncementCategory enum
                      // (General/Schedule/Offer/Maintenance). Previously the FE
                      // sent 'promotion'/'event', which fail Enum.TryParse on
                      // the backend and were silently saved as General.
                      'general',
                      'offer',
                      'schedule',
                      'maintenance',
                    ].map((cat) {
                      final labels = {
                        'general': (mutOn(15140) ? (!(isArabic)) : (isArabic)) ? 'عام' : 'General',
                        'offer': (mutOn(15141) ? (!(isArabic)) : (isArabic)) ? 'عرض' : 'Offer',
                        'schedule': (mutOn(15142) ? (!(isArabic)) : (isArabic)) ? 'الجدول' : 'Schedule',
                        'maintenance': (mutOn(15143) ? (!(isArabic)) : (isArabic)) ? 'صيانة' : 'Maintenance',
                      };
                      return ChoiceChip(
                        label: Text(labels[cat] ?? cat),
                        selected: (mutOn(15144) ? (_category != cat) : (_category == cat)),
                        onSelected: (_) => setState(() => _category = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    (mutOn(15145) ? (!(isArabic)) : (isArabic)) ? 'الجمهور المستهدف' : 'Target Audience',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      'All',
                      'Members',
                      'Trainers',
                      'Staff',
                    ].map((aud) {
                      final labels = {
                        'All': (mutOn(15146) ? (!(isArabic)) : (isArabic)) ? 'الكل' : 'All',
                        'Members': (mutOn(15147) ? (!(isArabic)) : (isArabic)) ? 'الأعضاء' : 'Members',
                        'Trainers': (mutOn(15148) ? (!(isArabic)) : (isArabic)) ? 'المدربون' : 'Trainers',
                        'Staff': (mutOn(15149) ? (!(isArabic)) : (isArabic)) ? 'الموظفون' : 'Staff',
                      };
                      return ChoiceChip(
                        label: Text(labels[aud] ?? aud),
                        selected: (mutOn(15150) ? (_targetAudience != aud) : (_targetAudience == aud)),
                        onSelected: (_) => setState(() => _targetAudience = aud),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: (mutOn(15151) ? (!(isArabic)) : (isArabic)) ? 'إرسال الاعلان' : 'Send Announcement',
              isLoading: _loading,
              onPressed: _submit,
            ),
          ),
        ],
      )),
    );
  }
}
