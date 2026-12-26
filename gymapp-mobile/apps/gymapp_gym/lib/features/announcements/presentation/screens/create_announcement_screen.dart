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
    if (!mutOn(14224)) { _titleController.dispose(); }
    if (!mutOn(14225)) { _bodyController.dispose(); }
    super.dispose();
  }

  Future<void> _submit() async {
    if ((mutOn(14226) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if (!mutOn(14227)) { setState(() => _loading = (mutOn(14228) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      // migrated to currentGymIdProvider
      final gymId = ref.read(currentGymIdProvider);
      if ((mutOn(14229) ? (!(gymId.isEmpty)) : mutOn(14230) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
        if (!mutOn(14231)) { throw const ApiException(
          message: 'No active gym selected.',
          errorCode: 'NO_ACTIVE_GYM',
        ); }
      }
      final userId = ref.read(authProvider).valueOrNull?.user?.id;
      if (userId == null || (mutOn(14234) ? (userId.isNotEmpty) : (userId.isEmpty))) {
        if (!mutOn(14235)) { throw const ApiException(
          message: 'User not authenticated.',
          errorCode: 'NO_USER',
        ); }
      }
      if (!mutOn(14236)) { await apiClient.post<void>(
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
      if (!mutOn(14237)) { ref.invalidate(announcementsProvider); }
      if ((mutOn(14238) ? (!(mounted)) : (mounted))) {
        if (!mutOn(14239)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (mutOn(14240) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                  ? 'تم إرسال الاعلان'
                  : 'Announcement sent',
            ),
          ),
        ); }
        if (!mutOn(14241)) { closeScreen(context, fallback: RoutePaths.announcements); }
      }
    } catch (e) {
      if ((mutOn(14242) ? (!(mounted)) : (mounted))) {
        if (!mutOn(14243)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(staffErrorText(e))),
        ); }
      }
    } finally {
      if ((mutOn(14244) ? (!(mounted)) : (mounted))) if (!mutOn(14245)) { setState(() => _loading = (mutOn(14246) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(14247) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(14248) ? (!(isArabic)) : (isArabic)) ? 'إعلان جديد' : 'New Announcement'),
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
                    label: (mutOn(14249) ? (!(isArabic)) : (isArabic)) ? 'العنوان' : 'Title',
                    hint: (mutOn(14250) ? (!(isArabic)) : (isArabic)) ? 'أدخل عنوان الاعلان' : 'Enter announcement title',
                    validator: (v) =>
                        v == null || (mutOn(14253) ? (v.isNotEmpty) : (v.isEmpty)) ? ((mutOn(14254) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _bodyController,
                    label: (mutOn(14255) ? (!(isArabic)) : (isArabic)) ? 'المحتوى' : 'Content',
                    hint: (mutOn(14256) ? (!(isArabic)) : (isArabic)) ? 'أدخل محتوى الاعلان' : 'Enter announcement content',
                    maxLines: 5,
                    validator: (v) =>
                        v == null || (mutOn(14259) ? (v.isNotEmpty) : (v.isEmpty)) ? ((mutOn(14260) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    (mutOn(14261) ? (!(isArabic)) : (isArabic)) ? 'التصنيف' : 'Category',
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
                        'general': (mutOn(14262) ? (!(isArabic)) : (isArabic)) ? 'عام' : 'General',
                        'offer': (mutOn(14263) ? (!(isArabic)) : (isArabic)) ? 'عرض' : 'Offer',
                        'schedule': (mutOn(14264) ? (!(isArabic)) : (isArabic)) ? 'الجدول' : 'Schedule',
                        'maintenance': (mutOn(14265) ? (!(isArabic)) : (isArabic)) ? 'صيانة' : 'Maintenance',
                      };
                      return ChoiceChip(
                        label: Text(labels[cat] ?? cat),
                        selected: (mutOn(14266) ? (_category != cat) : (_category == cat)),
                        onSelected: (_) => setState(() => _category = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    (mutOn(14267) ? (!(isArabic)) : (isArabic)) ? 'الجمهور المستهدف' : 'Target Audience',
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
                        'All': (mutOn(14268) ? (!(isArabic)) : (isArabic)) ? 'الكل' : 'All',
                        'Members': (mutOn(14269) ? (!(isArabic)) : (isArabic)) ? 'الأعضاء' : 'Members',
                        'Trainers': (mutOn(14270) ? (!(isArabic)) : (isArabic)) ? 'المدربون' : 'Trainers',
                        'Staff': (mutOn(14271) ? (!(isArabic)) : (isArabic)) ? 'الموظفون' : 'Staff',
                      };
                      return ChoiceChip(
                        label: Text(labels[aud] ?? aud),
                        selected: (mutOn(14272) ? (_targetAudience != aud) : (_targetAudience == aud)),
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
              text: (mutOn(14273) ? (!(isArabic)) : (isArabic)) ? 'إرسال الاعلان' : 'Send Announcement',
              isLoading: _loading,
              onPressed: _submit,
            ),
          ),
        ],
      )),
    );
  }
}
