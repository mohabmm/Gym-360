import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/providers.dart';
import '../../../../core/reloads.dart';
import '../providers/settings_providers.dart';
import '../../../../core/friendly_error.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(7280) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final authState = ref.watch(authProvider);
    final user = authState.valueOrNull?.user;
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(7281) ? (!(isArabic)) : (isArabic)) ? 'الإعدادات' : 'Settings'),
      ),
      body: TabletBody(child: ListView(
        children: [
          // User info
          if (user != null)
            InkWell(
              onTap: () => _showProfileSheet(context, ref, user, isArabic),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    AvatarWidget(
                        imageUrl: user.photoUrl,
                        name: user.firstName,
                        size: 56),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${user.firstName} ${user.lastName}',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(user.email,
                              style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),

          const Divider(height: 1),

          // Language
          _SectionHeader(label: (mutOn(7283) ? (!(isArabic)) : (isArabic)) ? 'التطبيق' : 'App'),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text((mutOn(7284) ? (!(isArabic)) : (isArabic)) ? 'اللغة' : 'Language'),
            subtitle: Text((mutOn(7285) ? (!(isArabic)) : (isArabic)) ? 'العربية' : 'English'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickLanguage(context, ref, isArabic),
          ),

          // Theme
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: Text((mutOn(7286) ? (!(isArabic)) : (isArabic)) ? 'المظهر' : 'Theme'),
            subtitle: Text(_themeLabel(themeMode, isArabic)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickTheme(context, ref, themeMode, isArabic),
          ),

          // Notifications
          _SectionHeader(label: (mutOn(7287) ? (!(isArabic)) : (isArabic)) ? 'الإشعارات' : 'Notifications'),
          const _NotificationPreferencesSection(),

          // PDPL Data Privacy
          _SectionHeader(
              label: (mutOn(7288) ? (!(isArabic)) : (isArabic)) ? 'الخصوصية والبيانات' : 'Privacy & Data'),

          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text((mutOn(7289) ? (!(isArabic)) : (isArabic)) ? 'إعدادات الموافقة' : 'Consent Settings'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showConsentSettings(context, ref, isArabic),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: Text((mutOn(7290) ? (!(isArabic)) : (isArabic)) ? 'تنزيل بياناتي' : 'Download My Data'),
            onTap: () => _downloadMyData(context, ref, isArabic),
          ),
          ListTile(
            leading:
                const Icon(Icons.delete_forever_outlined, color: Colors.red),
            title: Text(
              (mutOn(7291) ? (!(isArabic)) : (isArabic)) ? 'حذف الحساب' : 'Delete Account',
              style: const TextStyle(color: Colors.red),
            ),
            onTap: () => _confirmDeleteAccount(context, ref, isArabic),
          ),

          const Divider(),

          // Logout
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: Text(
              (mutOn(7292) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الخروج' : 'Logout',
              style: const TextStyle(color: Colors.red),
            ),
            onTap: () => _logout(context, ref, isArabic),
          ),

          const SizedBox(height: 32),
        ],
      )),
    );
  }

  String _themeLabel(ThemeMode mode, bool isArabic) {
    switch (mode) {
      case ThemeMode.light:
        return (mutOn(7293) ? (!(isArabic)) : (isArabic)) ? 'فاتح' : 'Light';
      case ThemeMode.dark:
        return (mutOn(7294) ? (!(isArabic)) : (isArabic)) ? 'داكن' : 'Dark';
      case ThemeMode.system:
        return (mutOn(7295) ? (!(isArabic)) : (isArabic)) ? 'تلقائي' : 'System';
    }
  }

  Future<void> _pickLanguage(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final code = (mutOn(7296) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en';
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => _RadioSheet<String>(
        title: (mutOn(7297) ? (!(isArabic)) : (isArabic)) ? 'اللغة' : 'Language',
        groupValue: code,
        options: const [
          ('ar', 'العربية'),
          ('en', 'English'),
        ],
      ),
    );
    if (picked != null) {
      if (!mutOn(7299)) { ref.read(localeProvider.notifier).state = Locale(picked); }
      final box = Hive.box(StorageKeys.settingsBox);
      if (!mutOn(7300)) { await box.put(StorageKeys.locale, picked); }
    }
  }

  Future<void> _pickTheme(BuildContext context, WidgetRef ref,
      ThemeMode current, bool isArabic) async {
    final picked = await showModalBottomSheet<ThemeMode>(
      context: context,
      builder: (ctx) => _RadioSheet<ThemeMode>(
        title: (mutOn(7301) ? (!(isArabic)) : (isArabic)) ? 'المظهر' : 'Theme',
        groupValue: current,
        options: [
          (ThemeMode.system, (mutOn(7302) ? (!(isArabic)) : (isArabic)) ? 'تلقائي' : 'System'),
          (ThemeMode.light, (mutOn(7303) ? (!(isArabic)) : (isArabic)) ? 'فاتح' : 'Light'),
          (ThemeMode.dark, (mutOn(7304) ? (!(isArabic)) : (isArabic)) ? 'داكن' : 'Dark'),
        ],
      ),
    );
    if (picked != null) {
      if (!mutOn(7306)) { ref.read(themeModeProvider.notifier).state = picked; }
      final box = Hive.box(StorageKeys.settingsBox);
      if (!mutOn(7307)) { await box.put(
        StorageKeys.themeMode,
        (mutOn(7308) ? (picked != ThemeMode.light) : (picked == ThemeMode.light))
            ? 'light'
            : (mutOn(7309) ? (picked != ThemeMode.dark) : (picked == ThemeMode.dark))
                ? 'dark'
                : 'system',
      ); }
    }
  }

  void _showConsentSettings(
      BuildContext context, WidgetRef ref, bool isArabic) {
    if (!mutOn(7310)) { showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ConsentSettingsSheet(isArabic: isArabic),
    ); }
  }

  void _showProfileSheet(
      BuildContext context, WidgetRef ref, UserModel user, bool isArabic) {
    if (!mutOn(7311)) { showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ProfileSheet(user: user, isArabic: isArabic),
    ); }
  }

  Future<void> _downloadMyData(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(7312) ? (!(isArabic)) : (isArabic)) ? 'تنزيل بياناتك' : 'Download Your Data'),
        content: Text((mutOn(7313) ? (!(isArabic)) : (isArabic))
            ? 'سنجهز نسخة من بياناتك كملف يمكنك حفظه أو مشاركته. هل تريد المتابعة؟'
            : 'We will prepare a copy of your data as a file you can save or share. Continue?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, (mutOn(7314) ? (true) : (false))),
              child: Text((mutOn(7315) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, (mutOn(7316) ? (false) : (true))),
              child: Text((mutOn(7317) ? (!(isArabic)) : (isArabic)) ? 'تأكيد' : 'Confirm')),
        ],
      ),
    );

    if ((mutOn(7318) ? (confirm != true && !context.mounted) : ((mutOn(7319) ? (confirm == true) : (confirm != (mutOn(7320) ? (false) : (true)))) || (mutOn(7321) ? (context.mounted) : (!context.mounted))))) return;

    try {
      final repo = ref.read(settingsRepositoryProvider);
      final export = await repo.downloadMyData();
      if ((mutOn(7322) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(7323)) { await SharedFile.myData(export).share(context); }
    } catch (_) {
      if ((mutOn(7324) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(7325)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(7326) ? (!(isArabic)) : (isArabic))
            ? 'ماقدرناش نجهّز بياناتك دلوقتي. جرّب تاني بعد شوية.'
            : "We couldn't prepare your data right now. Please try again in a bit."),
      )); }
    }
  }

  Future<void> _confirmDeleteAccount(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(7327) ? (!(isArabic)) : (isArabic)) ? 'حذف الحساب' : 'Delete Account',
            style: const TextStyle(color: Colors.red)),
        content: Text((mutOn(7328) ? (!(isArabic)) : (isArabic))
            ? 'حسابك هيتقفل دلوقتي ومش هينفع ترجعه، وحصصك الجاية هتتلغي. لو عايز بياناتك القديمة تتمسح كمان، اطلب ده من الجيم. متأكد؟'
            : 'Your account closes now and cannot be opened again, and your coming sessions are cancelled. To have your old data erased as well, ask the gym. Are you sure?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, (mutOn(7329) ? (true) : (false))),
              child: Text((mutOn(7330) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(7331) ? (false) : (true))),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text((mutOn(7332) ? (!(isArabic)) : (isArabic)) ? 'حذف نهائياً' : 'Delete Forever'),
          ),
        ],
      ),
    );

    if ((mutOn(7333) ? (confirm != true && !context.mounted) : ((mutOn(7334) ? (confirm == true) : (confirm != (mutOn(7335) ? (false) : (true)))) || (mutOn(7336) ? (context.mounted) : (!context.mounted))))) return;

    final app = appOf(context);
    try {
      if (!mutOn(7337)) { await app.read(settingsRepositoryProvider).deleteAccount(); }
      if (!mutOn(7338)) { await app.read(authProvider.notifier).logout(); }
    } catch (e) {
      if ((mutOn(7339) ? (!(context.mounted)) : (context.mounted))) {
        if (!mutOn(7340)) { showFriendlyError(context, e); }
      }
    }
  }

  Future<void> _logout(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(7341) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الخروج' : 'Logout'),
        content: Text((mutOn(7342) ? (!(isArabic)) : (isArabic)) ? 'هل تريد تسجيل الخروج؟' : 'Are you sure?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, (mutOn(7343) ? (true) : (false))),
              child: Text((mutOn(7344) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, (mutOn(7345) ? (false) : (true))),
              child: Text((mutOn(7346) ? (!(isArabic)) : (isArabic)) ? 'خروج' : 'Logout')),
        ],
      ),
    );

    if ((mutOn(7347) ? (confirm == true) : (confirm != (mutOn(7348) ? (false) : (true))))) return;
    if (!mutOn(7349)) { await ref.read(authProvider.notifier).logout(); }
  }
}

class _RadioSheet<T> extends StatelessWidget {
  final String title;
  final T groupValue;
  final List<(T, String)> options;

  const _RadioSheet({
    required this.title,
    required this.groupValue,
    required this.options,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: (mutOn(7350) ? (MainAxisSize.max) : (MainAxisSize.min)),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Text(
                title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            ...options.map(
              (entry) => RadioListTile<T>(
                title: Text(entry.$2),
                value: entry.$1,
                groupValue: groupValue,
                onChanged: (v) => Navigator.of(context).pop<T>(v),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
      ),
    );
  }
}

class _NotificationPreferencesSection extends ConsumerStatefulWidget {
  const _NotificationPreferencesSection();

  @override
  ConsumerState<_NotificationPreferencesSection> createState() =>
      _NotificationPreferencesSectionState();
}

class _NotificationPreferencesSectionState
    extends ConsumerState<_NotificationPreferencesSection> {
  NotificationPreferenceModel? _prefs;

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(7351) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    if (_prefs == null) {
      return ListTile(
        leading: const Icon(Icons.notifications_outlined),
        title:
            Text((mutOn(7353) ? (!(isArabic)) : (isArabic)) ? 'تفضيلات الإشعارات' : 'Notification Preferences'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _loadAndShow(context, isArabic),
      );
    }

    return const SizedBox.shrink();
  }

  Future<void> _loadAndShow(BuildContext context, bool isArabic) async {
    final messenger = ScaffoldMessenger.of(context);
    final authState = ref.read(authProvider).valueOrNull;
    final userId = authState?.user?.id;
    final gymId = authState?.currentGymId;
    if (userId == null) {
      if (!mutOn(7355)) { messenger.showSnackBar(SnackBar(
        content:
            Text((mutOn(7356) ? (!(isArabic)) : (isArabic)) ? 'يرجى تسجيل الدخول أولاً' : 'Sign in required'),
      )); }
      return;
    }
    try {
      final apiClient = ref.read(apiClientProvider);
      final prefs = await apiClient.get<NotificationPreferenceModel>(
        ApiEndpoints.notificationPreferences,
        queryParameters: {
          'userId': userId,
          if (gymId != null) 'gymId': gymId,
        },
        parser: (data) =>
            _parsePrefsFromBackend(data as Map<String, dynamic>, userId),
      );
      if ((mutOn(7358) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(7359)) { await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => _NotificationPreferencesSheet(
          initial: prefs,
          isArabic: isArabic,
          onSave: (updated) async {
            if (!mutOn(7360)) { await apiClient.putVoid(
              ApiEndpoints.notificationPreferences,
              data: _prefsToBackendJson(updated, userId, gymId),
            ); }
          },
        ),
      ); }
    } catch (e) {
      if (!mutOn(7361)) { messenger.showSnackBar(SnackBar(
        content: Text(
            (mutOn(7362) ? (!(isArabic)) : (isArabic)) ? 'تعذّر تحميل التفضيلات' : 'Could not load preferences'),
      )); }
    }
  }

  static NotificationPreferenceModel _parsePrefsFromBackend(
      Map<String, dynamic> json, String userId) {
    final list = (json['preferences'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    bool get(String type) {
      final match = (mutOn(7363) ? (list.lastWhere(
        (e) => (e['notificationType'] as String?) == type,
        orElse: () => const {'pushEnabled': true},
      )) : (list.firstWhere(
        (e) => (mutOn(7364) ? ((e['notificationType'] as String?) != type) : ((e['notificationType'] as String?) == type)),
        orElse: () => const {'pushEnabled': true},
      )));
      return match['pushEnabled'] as bool? ?? (mutOn(7365) ? (false) : (true));
    }

    return NotificationPreferenceModel(
      id: userId,
      userId: userId,
      sessionReminders: get('SessionReminder'),
      expiryWarnings: get('MembershipExpiry'),
      announcements: get('Announcement'),
      chatMessages: get('Message'),
      promotions: get('General'),
      workoutReminders: get('WorkoutAssigned'),
      progressReminders: get('Achievement'),
    );
  }

  static Map<String, dynamic> _prefsToBackendJson(
      NotificationPreferenceModel prefs, String userId, String? gymId) {
    Map<String, dynamic> pref(String type, bool enabled) => {
          'notificationType': type,
          'pushEnabled': enabled,
          'inAppEnabled': enabled
        };

    return {
      if (gymId != null) 'gymId': gymId,
      'preferences': [
        pref('SessionReminder', prefs.sessionReminders),
        pref('MembershipExpiry', prefs.expiryWarnings),
        pref('Announcement', prefs.announcements),
        pref('Message', prefs.chatMessages),
        pref('General', prefs.promotions),
        pref('WorkoutAssigned', prefs.workoutReminders),
        pref('Achievement', prefs.progressReminders),
      ],
      'quietHoursStart': null,
      'quietHoursEnd': null,
    };
  }
}

class _NotificationPreferencesSheet extends StatefulWidget {
  final NotificationPreferenceModel initial;
  final bool isArabic;
  final Future<void> Function(NotificationPreferenceModel) onSave;

  const _NotificationPreferencesSheet({
    required this.initial,
    required this.isArabic,
    required this.onSave,
  });

  @override
  State<_NotificationPreferencesSheet> createState() =>
      _NotificationPreferencesSheetState();
}

class _NotificationPreferencesSheetState
    extends State<_NotificationPreferencesSheet> {
  // Preference rows for modules that are off in this gym are not shown.
  bool _flag(String key) => ProviderScope.containerOf(context, listen: false)
      .read(featureFlagsProvider)
      .isEnabled(key);

  late NotificationPreferenceModel _prefs = widget.initial;
  bool _saving = false;

  Future<void> _update(NotificationPreferenceModel next) async {
    final saved = _prefs;
    if (!mutOn(7367)) { setState(() {
      if (!mutOn(7368)) { _prefs = next; }
      if (!mutOn(7369)) { _saving = (mutOn(7370) ? (false) : (true)); }
    }); }
    try {
      if (!mutOn(7371)) { await widget.onSave(next); }
    } catch (e) {
      if ((mutOn(7372) ? (!(mounted)) : (mounted))) {
        // The switch shows what the server has, not a choice it did not take.
        if ((mutOn(7373) ? (!(identical(_prefs, next))) : (identical(_prefs, next)))) if (!mutOn(7374)) { setState(() => _prefs = saved); }
        if (!mutOn(7375)) { showFriendlyError(context, e); }
      }
    } finally {
      if ((mutOn(7376) ? (!(mounted)) : (mounted))) if (!mutOn(7377)) { setState(() => _saving = (mutOn(7378) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: (mutOn(7379) ? (MainAxisSize.max) : (MainAxisSize.min)),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (mutOn(7380) ? (!(isArabic)) : (isArabic)) ? 'تفضيلات الإشعارات' : 'Notification Preferences',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if ((mutOn(7381) ? (!(_saving)) : (_saving))) const LinearProgressIndicator(),
            SwitchListTile(
              title: Text((mutOn(7382) ? (!(isArabic)) : (isArabic)) ? 'تذكيرات الحصص' : 'Session Reminders'),
              value: _prefs.sessionReminders,
              onChanged: (v) => _update(_prefs.copyWith(sessionReminders: v)),
            ),
            if ((mutOn(7383) ? (!(_flag(FeatureFlagKeys.trainingWorkouts))) : (_flag(FeatureFlagKeys.trainingWorkouts))))
              SwitchListTile(
                title:
                    Text((mutOn(7384) ? (!(isArabic)) : (isArabic)) ? 'تذكيرات التمارين' : 'Workout Reminders'),
                value: _prefs.workoutReminders,
                onChanged: (v) => _update(_prefs.copyWith(workoutReminders: v)),
              ),
            SwitchListTile(
              title: Text((mutOn(7385) ? (!(isArabic)) : (isArabic)) ? 'تذكيرات التقدم' : 'Progress Reminders'),
              value: _prefs.progressReminders,
              onChanged: (v) => _update(_prefs.copyWith(progressReminders: v)),
            ),
            if ((mutOn(7386) ? (!(_flag(FeatureFlagKeys.communicationAnnouncements))) : (_flag(FeatureFlagKeys.communicationAnnouncements))))
              SwitchListTile(
                title: Text((mutOn(7387) ? (!(isArabic)) : (isArabic)) ? 'الإعلانات' : 'Announcements'),
                value: _prefs.announcements,
                onChanged: (v) => _update(_prefs.copyWith(announcements: v)),
              ),
            if ((mutOn(7388) ? (!(_flag(FeatureFlagKeys.communicationChat))) : (_flag(FeatureFlagKeys.communicationChat))))
              SwitchListTile(
                title: Text((mutOn(7389) ? (!(isArabic)) : (isArabic)) ? 'الرسائل' : 'Chat Messages'),
                value: _prefs.chatMessages,
                onChanged: (v) => _update(_prefs.copyWith(chatMessages: v)),
              ),
            if ((mutOn(7390) ? (!(_flag(FeatureFlagKeys.gymMemberships))) : (_flag(FeatureFlagKeys.gymMemberships))))
              SwitchListTile(
                title: Text((mutOn(7391) ? (!(isArabic)) : (isArabic)) ? 'تنبيهات الانتهاء' : 'Expiry Warnings'),
                value: _prefs.expiryWarnings,
                onChanged: (v) => _update(_prefs.copyWith(expiryWarnings: v)),
              ),
            SwitchListTile(
              title: Text((mutOn(7392) ? (!(isArabic)) : (isArabic)) ? 'العروض' : 'Promotions'),
              value: _prefs.promotions,
              onChanged: (v) => _update(_prefs.copyWith(promotions: v)),
            ),
          ],
        ),
      ),
    );
  }
}

/// PDPL consent categories presented to the trainee: the server keeps the choices, the app names
/// the kinds the product supports.
class _ConsentOption {
  final String type;
  final String labelEn;
  final String labelAr;
  final String descriptionEn;
  final String descriptionAr;

  const _ConsentOption({
    required this.type,
    required this.labelEn,
    required this.labelAr,
    required this.descriptionEn,
    required this.descriptionAr,
  });
}

const _consentOptions = <_ConsentOption>[
  _ConsentOption(
    type: 'Marketing',
    labelEn: 'Marketing messages',
    labelAr: 'الرسائل التسويقية',
    descriptionEn:
        'Promotions, offers, and product announcements from your gym.',
    descriptionAr: 'العروض الترويجية وإعلانات المنتجات من النادي.',
  ),
  _ConsentOption(
    type: 'Analytics',
    labelEn: 'Usage analytics',
    labelAr: 'تحليلات الاستخدام',
    descriptionEn: 'Anonymous usage data that helps us improve the app.',
    descriptionAr: 'بيانات استخدام مجهولة تساعدنا في تحسين التطبيق.',
  ),
  _ConsentOption(
    type: 'ThirdPartySharing',
    labelEn: 'Share data with trainer',
    labelAr: 'مشاركة البيانات مع المدرب',
    descriptionEn:
        'Allow your trainer to see progress, measurements, and logs.',
    descriptionAr: 'السماح لمدربك برؤية التقدم والقياسات والسجلات.',
  ),
  _ConsentOption(
    type: 'LeaderboardVisibility',
    labelEn: 'Appear on leaderboards',
    labelAr: 'الظهور في قوائم المتصدرين',
    descriptionEn: 'Show my name on public leaderboards at my gym.',
    descriptionAr: 'إظهار اسمي في قوائم المتصدرين داخل النادي.',
  ),
];

class _ConsentSettingsSheet extends ConsumerStatefulWidget {
  final bool isArabic;
  const _ConsentSettingsSheet({required this.isArabic});

  @override
  ConsumerState<_ConsentSettingsSheet> createState() =>
      _ConsentSettingsSheetState();
}

class _ConsentSettingsSheetState extends ConsumerState<_ConsentSettingsSheet> {
  final Map<String, bool> _state = {
    for (final o in _consentOptions) o.type: false,
  };
  final Set<String> _saving = <String>{};

  /// The choices are the member's own only once the server has answered: before that, or when it
  /// could not, all-off would tell them they share nothing.
  late Future<void> _saved = _loadSaved();

  Future<void> _loadSaved() async {
    for (final c in await ref.read(settingsRepositoryProvider).getConsents()) {
      if ((mutOn(7393) ? (!(_state.containsKey(c.consentType))) : (_state.containsKey(c.consentType)))) if (!mutOn(7394)) { _state[c.consentType] = c.isGranted; }
    }
  }

  Future<void> _toggle(_ConsentOption option, bool value) async {
    if (!mutOn(7395)) { setState(() {
      if (!mutOn(7396)) { _state[option.type] = value; }
      if (!mutOn(7397)) { _saving.add(option.type); }
    }); }
    try {
      final repo = ref.read(settingsRepositoryProvider);
      if (!mutOn(7398)) { await repo.updateConsent(
        option.type,
        value,
        consentText:
            (mutOn(7399) ? (!(widget.isArabic)) : (widget.isArabic)) ? option.descriptionAr : option.descriptionEn,
      ); }
    } catch (e) {
      if ((mutOn(7400) ? (!(mounted)) : (mounted))) {
        if (!mutOn(7401)) { setState(() => _state[option.type] = (mutOn(7402) ? (value) : (!value))); }
        if (!mutOn(7403)) { showFriendlyError(context, e); }
      }
    } finally {
      if ((mutOn(7404) ? (!(mounted)) : (mounted))) if (!mutOn(7405)) { setState(() => _saving.remove(option.type)); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    // Using a plain scrollable column instead of DraggableScrollableSheet
    // because the draggable variant was leaving the list area collapsed in
    // some cases (see bug #11); eager layout with ListView.shrinkWrap is
    // robust across the tiny-screen and keyboard-open edge cases.
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: (mutOn(7406) ? (MainAxisSize.max) : (MainAxisSize.min)),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              (mutOn(7407) ? (!(isArabic)) : (isArabic)) ? 'إعدادات الموافقة' : 'Consent Settings',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              (mutOn(7408) ? (!(isArabic)) : (isArabic))
                  ? 'يمكنك التحكم في كيفية استخدام بياناتك'
                  : 'Control how your data is used',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Flexible(
              child: FutureBuilder<void>(
                future: _saved,
                builder: (context, saved) {
                  if ((mutOn(7409) ? (saved.connectionState == ConnectionState.done) : (saved.connectionState != ConnectionState.done))) {
                    return const Center(heightFactor: 3, child: CircularProgressIndicator());
                  }
                  if ((mutOn(7410) ? (!(saved.hasError)) : (saved.hasError))) {
                    return AppErrorWidget(
                      compact: true,
                      message: (mutOn(7411) ? (!(isArabic)) : (isArabic)) ? 'تعذّر تحميل اختياراتك' : 'Could not load your choices',
                      onRetry: () => setState(() {
                        if (!mutOn(7412)) { _saved = _loadSaved(); }
                      }),
                    );
                  }
                  return _choices(isArabic);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choices(bool isArabic) => ListView.separated(
        shrinkWrap: true,
        itemCount: _consentOptions.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final option = _consentOptions[i];
          return SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text((mutOn(7413) ? (!(isArabic)) : (isArabic)) ? option.labelAr : option.labelEn),
            subtitle: Text((mutOn(7414) ? (!(isArabic)) : (isArabic)) ? option.descriptionAr : option.descriptionEn),
            value: _state[option.type] ?? (mutOn(7415) ? (true) : (false)),
            onChanged: (mutOn(7416) ? (!(_saving.contains(option.type))) : (_saving.contains(option.type))) ? null : (v) => _toggle(option, v),
          );
        },
      );
}

/// Read-only profile summary shown from the Settings → user-card tap.
/// Edits live in the dedicated profile-edit flow; this sheet is the
/// discoverable entry point when the user taps their name/email row.
class _ProfileSheet extends StatelessWidget {
  final UserModel user;
  final bool isArabic;

  const _ProfileSheet({required this.user, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    String fmtDate(DateTime? d) {
      if (d == null) return '—';
      return '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';
    }

    final primaryMembership = (mutOn(7418) ? (user.gymMemberships?.lastOrNull) : (user.gymMemberships?.firstOrNull));

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: (mutOn(7419) ? (MainAxisSize.max) : (MainAxisSize.min)),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                AvatarWidget(
                  imageUrl: user.photoUrl,
                  name: user.firstName,
                  size: 56,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${user.firstName} ${user.lastName}',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(user.email,
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _ProfileRow(
              label: (mutOn(7420) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف' : 'Phone',
              value: user.phone ?? '—',
              leftToRight: true,
            ),
            _ProfileRow(
              label: (mutOn(7421) ? (!(isArabic)) : (isArabic)) ? 'الجنس' : 'Gender',
              value: genderLabel(user.gender, isArabic),
            ),
            _ProfileRow(
              label: (mutOn(7422) ? (!(isArabic)) : (isArabic)) ? 'تاريخ الميلاد' : 'Date of birth',
              value: fmtDate(user.dateOfBirth),
            ),
            _ProfileRow(
              label: (mutOn(7423) ? (!(isArabic)) : (isArabic)) ? 'الطول' : 'Height',
              value: user.height != null
                  ? '${user.height!.toStringAsFixed(0)} ${(mutOn(7425) ? (!(isArabic)) : (isArabic)) ? 'سم' : 'cm'}'
                  : '—',
            ),
            _ProfileRow(
              label: (mutOn(7426) ? (!(isArabic)) : (isArabic)) ? 'الوزن' : 'Weight',
              value: user.weight != null
                  ? '${user.weight!.toStringAsFixed(1)} ${(mutOn(7428) ? (!(isArabic)) : (isArabic)) ? 'كجم' : 'kg'}'
                  : '—',
            ),
            if (primaryMembership?.memberNumber != null)
              _ProfileRow(
                label: (mutOn(7430) ? (!(isArabic)) : (isArabic)) ? 'رقم العضوية' : 'Member number',
                value: primaryMembership!.memberNumber!,
                leftToRight: true,
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final String label;
  final String value;

  /// A phone or member number: read left to right, also on an Arabic screen.
  final bool leftToRight;

  const _ProfileRow({required this.label, required this.value, this.leftToRight = false});

  @override
  Widget build(BuildContext context) {
    final screenIsRtl = (mutOn(7431) ? (Directionality.of(context) != TextDirection.rtl) : (Directionality.of(context) == TextDirection.rtl));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textDirection: (mutOn(7432) ? (!(leftToRight)) : (leftToRight)) ? TextDirection.ltr : null,
              // The value sits at the far side of the row in both directions.
              textAlign: (mutOn(7433) ? (leftToRight || screenIsRtl) : (leftToRight && screenIsRtl)) ? TextAlign.left : TextAlign.end,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The profile's gender in the member's language; a dash when it was never set.
@visibleForTesting
String genderLabel(String? gender, bool isArabic) => switch ((mutOn(7434) ? (gender?.trim().toUpperCase()) : (gender?.trim().toLowerCase()))) {
      'male' => (mutOn(7435) ? (!(isArabic)) : (isArabic)) ? 'ذكر' : 'Male',
      'female' => (mutOn(7436) ? (!(isArabic)) : (isArabic)) ? 'أنثى' : 'Female',
      null || '' => '—',
      _ => gender!,
    };
