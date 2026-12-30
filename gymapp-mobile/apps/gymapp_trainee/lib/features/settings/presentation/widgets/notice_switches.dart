import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/friendly_error.dart';
import '../../../../core/providers.dart';
import '../../data/notice_prefs.dart';

/// Opens [NoticeSwitches] with what the server has saved.
class NoticeSwitchesRow extends ConsumerWidget {
  const NoticeSwitchesRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return ListTile(
      leading: const Icon(Icons.notifications_outlined),
      title: Text(isArabic ? 'تفضيلات الإشعارات' : 'Notification Preferences'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _open(context, ref, isArabic),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref, bool isArabic) async {
    final messenger = ScaffoldMessenger.of(context);
    final signedIn = ref.read(authProvider).valueOrNull;
    final userId = signedIn?.user?.id;
    if (userId == null) return;
    final gymId = signedIn?.currentGymId;
    try {
      final saved = await ref.read(apiClientProvider).get<NoticePrefs>(
            ApiEndpoints.notificationPreferences,
            queryParameters: {'userId': userId, if (gymId != null) 'gymId': gymId},
            parser: (data) => NoticePrefs.fromJson(data as Map<String, dynamic>),
          );
      if (!context.mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => NoticeSwitches(saved: saved, gymId: gymId),
      );
    } catch (_) {
      messenger.showSnackBar(SnackBar(
        content: Text(isArabic ? 'تعذّر تحميل التفضيلات' : 'Could not load preferences'),
      ));
    }
  }
}

/// One switch per group of notices this gym sends, saved as it is moved.
class NoticeSwitches extends ConsumerStatefulWidget {
  final NoticePrefs saved;
  final String? gymId;

  const NoticeSwitches({super.key, required this.saved, required this.gymId});

  @override
  ConsumerState<NoticeSwitches> createState() => _NoticeSwitchesState();
}

class _NoticeSwitchesState extends ConsumerState<NoticeSwitches> {
  late NoticePrefs _prefs = widget.saved;
  bool _saving = false;

  Future<void> _set(MemberNotices notices, bool on) async {
    // Told also to a member who left the sheet before the answer.
    final tell = errorTeller(context);
    final before = _prefs;
    final next = before.withSwitched(notices, on);
    setState(() {
      _prefs = next;
      _saving = true;
    });
    try {
      await ref
          .read(apiClientProvider)
          .putVoid(ApiEndpoints.notificationPreferences, data: next.toSave(notices, gymId: widget.gymId));
    } catch (e) {
      tell(e);
      // The switch shows what the server has, not a choice it did not take.
      if (mounted && identical(_prefs, next)) setState(() => _prefs = before);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);
    final sentHere = MemberNotices.values.where((n) => n.isSentIn((key) => ref.watch(isFeatureEnabledProvider(key))));
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(isArabic ? 'تفضيلات الإشعارات' : 'Notification Preferences', style: theme.textTheme.titleLarge),
            if (_saving) const LinearProgressIndicator(),
            const SizedBox(height: 4),
            for (final notices in sentHere)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(notices.title(isArabic)),
                subtitle: Text(notices.about(isArabic)),
                value: _prefs.isOn(notices),
                onChanged: (on) => _set(notices, on),
              ),
            const SizedBox(height: 8),
            Text(
              isArabic
                  ? 'المقفول هنا بيسكت على الموبايل بس، وبيفضل في صفحة الإشعارات. تغيير كلمة المرور والتأكد من حصصك بيوصلوا دايمًا.'
                  : 'What you turn off stays quiet on your phone and is still in the notifications page. '
                      'A changed password and questions about your sessions always arrive.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

extension on MemberNotices {
  String title(bool isArabic) => switch (this) {
        MemberNotices.sessions => isArabic ? 'حصصك' : 'Your sessions',
        MemberNotices.plans => isArabic ? 'خطتك' : 'Your plan',
        MemberNotices.packages => isArabic ? 'باقتك' : 'Your package',
        MemberNotices.afterTrial => isArabic ? 'الاشتراك بعد الحصص التجريبية' : 'Joining after the trial sessions',
        MemberNotices.wins => isArabic ? 'إنجازاتك' : 'Your wins',
        MemberNotices.announcements => isArabic ? 'الإعلانات' : 'Announcements',
        MemberNotices.messages => isArabic ? 'الرسائل' : 'Chat messages',
      };

  String about(bool isArabic) => switch (this) {
        MemberNotices.sessions =>
          isArabic ? 'حصة اتسجلت، وملخصها من مدربك وصل' : 'A session was recorded, or its recap from your coach is ready',
        MemberNotices.plans =>
          isArabic ? 'خطة جديدة من مدربك، أو تعديل فيها' : 'A new plan from your coach, or a change in it',
        MemberNotices.packages =>
          isArabic ? 'باقة جديدة اتفتحت، أو حصصك قربت تخلص' : 'A new package was opened, or your sessions are running out',
        MemberNotices.afterTrial => isArabic ? 'تذكير بباقات الجيم مع مدربك' : "Reminders of the gym's packages with your coach",
        MemberNotices.wins => isArabic ? 'إنجاز جديد، أو رد الجيم على قصة نجاحك' : 'A new win, or the gym\'s answer to your story',
        MemberNotices.announcements => isArabic ? 'أخبار الجيم' : 'News from the gym',
        MemberNotices.messages => isArabic ? 'رسالة جديدة في المحادثة' : 'A new message in the chat',
      };
}
