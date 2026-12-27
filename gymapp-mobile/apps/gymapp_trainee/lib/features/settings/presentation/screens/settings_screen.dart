import 'package:gymapp_core/mut_switch.dart'; import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/providers.dart';
import '../../../../core/share_file.dart';
import '../providers/settings_providers.dart';
import '../../../../core/friendly_error.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(7465) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final authState = ref.watch(authProvider);
    final user = authState.valueOrNull?.user;
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(7466) ? (!(isArabic)) : (isArabic)) ? 'الإعدادات' : 'Settings'),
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
          _SectionHeader(label: (mutOn(7468) ? (!(isArabic)) : (isArabic)) ? 'التطبيق' : 'App'),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text((mutOn(7469) ? (!(isArabic)) : (isArabic)) ? 'اللغة' : 'Language'),
            subtitle: Text((mutOn(7470) ? (!(isArabic)) : (isArabic)) ? 'العربية' : 'English'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickLanguage(context, ref, isArabic),
          ),

          // Theme
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: Text((mutOn(7471) ? (!(isArabic)) : (isArabic)) ? 'المظهر' : 'Theme'),
            subtitle: Text(_themeLabel(themeMode, isArabic)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickTheme(context, ref, themeMode, isArabic),
          ),

          // Unit system
          ListTile(
            leading: const Icon(Icons.straighten),
            title: Text((mutOn(7472) ? (!(isArabic)) : (isArabic)) ? 'نظام القياس' : 'Unit System'),
            subtitle: Text(_unitLabel(ref.watch(unitSystemProvider), isArabic)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickUnitSystem(
              context,
              ref,
              ref.watch(unitSystemProvider),
              isArabic,
            ),
          ),

          const _TestModeSwitch(),

          // Notifications
          _SectionHeader(label: (mutOn(7473) ? (!(isArabic)) : (isArabic)) ? 'الإشعارات' : 'Notifications'),
          const _NotificationPreferencesSection(),

          // PDPL Data Privacy
          _SectionHeader(
              label: (mutOn(7474) ? (!(isArabic)) : (isArabic)) ? 'الخصوصية والبيانات' : 'Privacy & Data'),

          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text((mutOn(7475) ? (!(isArabic)) : (isArabic)) ? 'إعدادات الموافقة' : 'Consent Settings'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showConsentSettings(context, ref, isArabic),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: Text((mutOn(7476) ? (!(isArabic)) : (isArabic)) ? 'تنزيل بياناتي' : 'Download My Data'),
            onTap: () => _downloadMyData(context, ref, isArabic),
          ),
          ListTile(
            leading:
                const Icon(Icons.delete_forever_outlined, color: Colors.red),
            title: Text(
              (mutOn(7477) ? (!(isArabic)) : (isArabic)) ? 'حذف الحساب' : 'Delete Account',
              style: const TextStyle(color: Colors.red),
            ),
            onTap: () => _confirmDeleteAccount(context, ref, isArabic),
          ),

          const Divider(),

          // Logout
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: Text(
              (mutOn(7478) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الخروج' : 'Logout',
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
        return (mutOn(7479) ? (!(isArabic)) : (isArabic)) ? 'فاتح' : 'Light';
      case ThemeMode.dark:
        return (mutOn(7480) ? (!(isArabic)) : (isArabic)) ? 'داكن' : 'Dark';
      case ThemeMode.system:
        return (mutOn(7481) ? (!(isArabic)) : (isArabic)) ? 'تلقائي' : 'System';
    }
  }

  String _unitLabel(UnitSystem unit, bool isArabic) {
    return (mutOn(7482) ? (unit != UnitSystem.imperial) : (unit == UnitSystem.imperial))
        ? ((mutOn(7483) ? (!(isArabic)) : (isArabic)) ? 'إمبريالي' : 'Imperial')
        : ((mutOn(7484) ? (!(isArabic)) : (isArabic)) ? 'متري' : 'Metric');
  }

  Future<void> _pickLanguage(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final code = (mutOn(7485) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en';
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => _RadioSheet<String>(
        title: (mutOn(7486) ? (!(isArabic)) : (isArabic)) ? 'اللغة' : 'Language',
        groupValue: code,
        options: const [
          ('ar', 'العربية'),
          ('en', 'English'),
        ],
      ),
    );
    if (picked != null) {
      if (!mutOn(7488)) { ref.read(localeProvider.notifier).state = Locale(picked); }
      final box = Hive.box(StorageKeys.settingsBox);
      if (!mutOn(7489)) { await box.put(StorageKeys.locale, picked); }
    }
  }

  Future<void> _pickTheme(BuildContext context, WidgetRef ref,
      ThemeMode current, bool isArabic) async {
    final picked = await showModalBottomSheet<ThemeMode>(
      context: context,
      builder: (ctx) => _RadioSheet<ThemeMode>(
        title: (mutOn(7490) ? (!(isArabic)) : (isArabic)) ? 'المظهر' : 'Theme',
        groupValue: current,
        options: [
          (ThemeMode.system, (mutOn(7491) ? (!(isArabic)) : (isArabic)) ? 'تلقائي' : 'System'),
          (ThemeMode.light, (mutOn(7492) ? (!(isArabic)) : (isArabic)) ? 'فاتح' : 'Light'),
          (ThemeMode.dark, (mutOn(7493) ? (!(isArabic)) : (isArabic)) ? 'داكن' : 'Dark'),
        ],
      ),
    );
    if (picked != null) {
      if (!mutOn(7495)) { ref.read(themeModeProvider.notifier).state = picked; }
      final box = Hive.box(StorageKeys.settingsBox);
      if (!mutOn(7496)) { await box.put(
        StorageKeys.themeMode,
        (mutOn(7497) ? (picked != ThemeMode.light) : (picked == ThemeMode.light))
            ? 'light'
            : (mutOn(7498) ? (picked != ThemeMode.dark) : (picked == ThemeMode.dark))
                ? 'dark'
                : 'system',
      ); }
    }
  }

  Future<void> _pickUnitSystem(BuildContext context, WidgetRef ref,
      UnitSystem current, bool isArabic) async {
    final picked = await showModalBottomSheet<UnitSystem>(
      context: context,
      builder: (ctx) => _RadioSheet<UnitSystem>(
        title: (mutOn(7499) ? (!(isArabic)) : (isArabic)) ? 'نظام القياس' : 'Unit System',
        groupValue: current,
        options: [
          (UnitSystem.metric, (mutOn(7500) ? (!(isArabic)) : (isArabic)) ? 'متري' : 'Metric'),
          (UnitSystem.imperial, (mutOn(7501) ? (!(isArabic)) : (isArabic)) ? 'إمبريالي' : 'Imperial'),
        ],
      ),
    );
    if (picked != null) {
      if (!mutOn(7503)) { ref.read(unitSystemProvider.notifier).state = picked; }
      final box = Hive.box(StorageKeys.settingsBox);
      if (!mutOn(7504)) { await box.put(
        StorageKeys.unitSystem,
        (mutOn(7505) ? (picked != UnitSystem.imperial) : (picked == UnitSystem.imperial)) ? 'imperial' : 'metric',
      ); }
    }
  }

  void _showConsentSettings(
      BuildContext context, WidgetRef ref, bool isArabic) {
    if (!mutOn(7506)) { showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ConsentSettingsSheet(isArabic: isArabic),
    ); }
  }

  void _showProfileSheet(
      BuildContext context, WidgetRef ref, UserModel user, bool isArabic) {
    if (!mutOn(7507)) { showModalBottomSheet(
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
        title: Text((mutOn(7508) ? (!(isArabic)) : (isArabic)) ? 'تنزيل بياناتك' : 'Download Your Data'),
        content: Text((mutOn(7509) ? (!(isArabic)) : (isArabic))
            ? 'سنجهز نسخة من بياناتك كملف يمكنك حفظه أو مشاركته. هل تريد المتابعة؟'
            : 'We will prepare a copy of your data as a file you can save or share. Continue?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, (mutOn(7510) ? (true) : (false))),
              child: Text((mutOn(7511) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, (mutOn(7512) ? (false) : (true))),
              child: Text((mutOn(7513) ? (!(isArabic)) : (isArabic)) ? 'تأكيد' : 'Confirm')),
        ],
      ),
    );

    if ((mutOn(7514) ? (confirm != true && !context.mounted) : ((mutOn(7515) ? (confirm == true) : (confirm != (mutOn(7516) ? (false) : (true)))) || (mutOn(7517) ? (context.mounted) : (!context.mounted))))) return;

    try {
      final repo = ref.read(settingsRepositoryProvider);
      final export = await repo.downloadMyData();
      final file = SharedFile(
        bytes: utf8.encode(const JsonEncoder.withIndent('  ').convert(export)),
        name: 'my_gym360_data.json',
        mimeType: 'application/json',
      );
      if ((mutOn(7518) ? (context.mounted) : (!context.mounted))) return;
      final box = context.findRenderObject() as RenderBox?;
      if (!mutOn(7519)) { await SharePlus.instance.share(
        file.params(origin: box == null ? null : box.localToGlobal(Offset.zero) & box.size),
      ); }
    } catch (_) {
      if ((mutOn(7521) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(7522)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(7523) ? (!(isArabic)) : (isArabic))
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
        title: Text((mutOn(7524) ? (!(isArabic)) : (isArabic)) ? 'حذف الحساب' : 'Delete Account',
            style: const TextStyle(color: Colors.red)),
        content: Text((mutOn(7525) ? (!(isArabic)) : (isArabic))
            ? 'هذا الإجراء لا يمكن التراجع عنه. سيتم حذف جميع بياناتك نهائياً. هل أنت متأكد؟'
            : 'This action cannot be undone. All your data will be permanently deleted. Are you sure?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, (mutOn(7526) ? (true) : (false))),
              child: Text((mutOn(7527) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(7528) ? (false) : (true))),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text((mutOn(7529) ? (!(isArabic)) : (isArabic)) ? 'حذف نهائياً' : 'Delete Forever'),
          ),
        ],
      ),
    );

    if ((mutOn(7530) ? (confirm != true && !context.mounted) : ((mutOn(7531) ? (confirm == true) : (confirm != (mutOn(7532) ? (false) : (true)))) || (mutOn(7533) ? (context.mounted) : (!context.mounted))))) return;

    try {
      final repo = ref.read(settingsRepositoryProvider);
      if (!mutOn(7534)) { await repo.deleteAccount(); }
      if (!mutOn(7535)) { await ref.read(authProvider.notifier).logout(); }
    } catch (e) {
      if ((mutOn(7536) ? (!(context.mounted)) : (context.mounted))) {
        if (!mutOn(7537)) { showFriendlyError(context, e); }
      }
    }
  }

  Future<void> _logout(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(7538) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الخروج' : 'Logout'),
        content: Text((mutOn(7539) ? (!(isArabic)) : (isArabic)) ? 'هل تريد تسجيل الخروج؟' : 'Are you sure?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, (mutOn(7540) ? (true) : (false))),
              child: Text((mutOn(7541) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, (mutOn(7542) ? (false) : (true))),
              child: Text((mutOn(7543) ? (!(isArabic)) : (isArabic)) ? 'خروج' : 'Logout')),
        ],
      ),
    );

    if ((mutOn(7544) ? (confirm == true) : (confirm != (mutOn(7545) ? (false) : (true))))) return;
    if (!mutOn(7546)) { await ref.read(authProvider.notifier).logout(); }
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
          mainAxisSize: (mutOn(7547) ? (MainAxisSize.max) : (MainAxisSize.min)),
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
    final isArabic = (mutOn(7548) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    if (_prefs == null) {
      return ListTile(
        leading: const Icon(Icons.notifications_outlined),
        title:
            Text((mutOn(7550) ? (!(isArabic)) : (isArabic)) ? 'تفضيلات الإشعارات' : 'Notification Preferences'),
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
      if (!mutOn(7552)) { messenger.showSnackBar(SnackBar(
        content:
            Text((mutOn(7553) ? (!(isArabic)) : (isArabic)) ? 'يرجى تسجيل الدخول أولاً' : 'Sign in required'),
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
      if ((mutOn(7555) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(7556)) { await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => _NotificationPreferencesSheet(
          initial: prefs,
          isArabic: isArabic,
          onSave: (updated) async {
            if (!mutOn(7557)) { await apiClient.putVoid(
              ApiEndpoints.notificationPreferences,
              data: _prefsToBackendJson(updated, userId, gymId),
            ); }
          },
        ),
      ); }
    } catch (e) {
      if (!mutOn(7558)) { messenger.showSnackBar(SnackBar(
        content: Text(
            (mutOn(7559) ? (!(isArabic)) : (isArabic)) ? 'تعذّر تحميل التفضيلات' : 'Could not load preferences'),
      )); }
    }
  }

  static NotificationPreferenceModel _parsePrefsFromBackend(
      Map<String, dynamic> json, String userId) {
    final list = (json['preferences'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    bool get(String type) {
      final match = (mutOn(7560) ? (list.lastWhere(
        (e) => (e['notificationType'] as String?) == type,
        orElse: () => const {'pushEnabled': true},
      )) : (list.firstWhere(
        (e) => (mutOn(7561) ? ((e['notificationType'] as String?) != type) : ((e['notificationType'] as String?) == type)),
        orElse: () => const {'pushEnabled': true},
      )));
      return match['pushEnabled'] as bool? ?? (mutOn(7562) ? (false) : (true));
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
    if (!mutOn(7564)) { setState(() {
      if (!mutOn(7565)) { _prefs = next; }
      if (!mutOn(7566)) { _saving = (mutOn(7567) ? (false) : (true)); }
    }); }
    try {
      if (!mutOn(7568)) { await widget.onSave(next); }
    } catch (e) {
      if ((mutOn(7569) ? (!(mounted)) : (mounted))) {
        // The switch shows what the server has, not a choice it did not take.
        if ((mutOn(7570) ? (!(identical(_prefs, next))) : (identical(_prefs, next)))) if (!mutOn(7571)) { setState(() => _prefs = saved); }
        if (!mutOn(7572)) { showFriendlyError(context, e); }
      }
    } finally {
      if ((mutOn(7573) ? (!(mounted)) : (mounted))) if (!mutOn(7574)) { setState(() => _saving = (mutOn(7575) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: (mutOn(7576) ? (MainAxisSize.max) : (MainAxisSize.min)),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (mutOn(7577) ? (!(isArabic)) : (isArabic)) ? 'تفضيلات الإشعارات' : 'Notification Preferences',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if ((mutOn(7578) ? (!(_saving)) : (_saving))) const LinearProgressIndicator(),
            SwitchListTile(
              title: Text((mutOn(7579) ? (!(isArabic)) : (isArabic)) ? 'تذكيرات الحصص' : 'Session Reminders'),
              value: _prefs.sessionReminders,
              onChanged: (v) => _update(_prefs.copyWith(sessionReminders: v)),
            ),
            if ((mutOn(7580) ? (!(_flag(FeatureFlagKeys.trainingWorkouts))) : (_flag(FeatureFlagKeys.trainingWorkouts))))
              SwitchListTile(
                title:
                    Text((mutOn(7581) ? (!(isArabic)) : (isArabic)) ? 'تذكيرات التمارين' : 'Workout Reminders'),
                value: _prefs.workoutReminders,
                onChanged: (v) => _update(_prefs.copyWith(workoutReminders: v)),
              ),
            SwitchListTile(
              title: Text((mutOn(7582) ? (!(isArabic)) : (isArabic)) ? 'تذكيرات التقدم' : 'Progress Reminders'),
              value: _prefs.progressReminders,
              onChanged: (v) => _update(_prefs.copyWith(progressReminders: v)),
            ),
            if ((mutOn(7583) ? (!(_flag(FeatureFlagKeys.communicationAnnouncements))) : (_flag(FeatureFlagKeys.communicationAnnouncements))))
              SwitchListTile(
                title: Text((mutOn(7584) ? (!(isArabic)) : (isArabic)) ? 'الإعلانات' : 'Announcements'),
                value: _prefs.announcements,
                onChanged: (v) => _update(_prefs.copyWith(announcements: v)),
              ),
            if ((mutOn(7585) ? (!(_flag(FeatureFlagKeys.communicationChat))) : (_flag(FeatureFlagKeys.communicationChat))))
              SwitchListTile(
                title: Text((mutOn(7586) ? (!(isArabic)) : (isArabic)) ? 'الرسائل' : 'Chat Messages'),
                value: _prefs.chatMessages,
                onChanged: (v) => _update(_prefs.copyWith(chatMessages: v)),
              ),
            if ((mutOn(7587) ? (!(_flag(FeatureFlagKeys.gymMemberships))) : (_flag(FeatureFlagKeys.gymMemberships))))
              SwitchListTile(
                title: Text((mutOn(7588) ? (!(isArabic)) : (isArabic)) ? 'تنبيهات الانتهاء' : 'Expiry Warnings'),
                value: _prefs.expiryWarnings,
                onChanged: (v) => _update(_prefs.copyWith(expiryWarnings: v)),
              ),
            SwitchListTile(
              title: Text((mutOn(7589) ? (!(isArabic)) : (isArabic)) ? 'العروض' : 'Promotions'),
              value: _prefs.promotions,
              onChanged: (v) => _update(_prefs.copyWith(promotions: v)),
            ),
          ],
        ),
      ),
    );
  }
}

/// PDPL consent categories presented to the trainee. The backend only exposes
/// a POST /identity/consent endpoint (no GET), so we render a static list of
/// the consent types the product supports; toggling a row records the user's
/// choice through the existing POST.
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

  @override
  void initState() {
    super.initState();
    if (!mutOn(7590)) { _loadSaved(); }
  }

  /// Shows the choices the member already saved, instead of all-off.
  Future<void> _loadSaved() async {
    try {
      final saved = await ref.read(settingsRepositoryProvider).getConsents();
      if ((mutOn(7591) ? (mounted) : (!mounted))) return;
      if (!mutOn(7592)) { setState(() {
        for (final c in saved) {
          if ((mutOn(7593) ? (_state.containsKey(c.consentType) ||
              !_saving.contains(c.consentType)) : (_state.containsKey(c.consentType) &&
              (mutOn(7594) ? (_saving.contains(c.consentType)) : (!_saving.contains(c.consentType)))))) {
            if (!mutOn(7595)) { _state[c.consentType] = c.isGranted; }
          }
        }
      }); }
    } catch (_) {
      // Keep the defaults; the member can still change each choice.
    }
  }

  Future<void> _toggle(_ConsentOption option, bool value) async {
    if (!mutOn(7596)) { setState(() {
      if (!mutOn(7597)) { _state[option.type] = value; }
      if (!mutOn(7598)) { _saving.add(option.type); }
    }); }
    try {
      final repo = ref.read(settingsRepositoryProvider);
      if (!mutOn(7599)) { await repo.updateConsent(
        option.type,
        value,
        consentText:
            (mutOn(7600) ? (!(widget.isArabic)) : (widget.isArabic)) ? option.descriptionAr : option.descriptionEn,
      ); }
    } catch (e) {
      if ((mutOn(7601) ? (!(mounted)) : (mounted))) {
        if (!mutOn(7602)) { setState(() => _state[option.type] = (mutOn(7603) ? (value) : (!value))); }
        if (!mutOn(7604)) { showFriendlyError(context, e); }
      }
    } finally {
      if ((mutOn(7605) ? (!(mounted)) : (mounted))) if (!mutOn(7606)) { setState(() => _saving.remove(option.type)); }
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
          mainAxisSize: (mutOn(7607) ? (MainAxisSize.max) : (MainAxisSize.min)),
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
              (mutOn(7608) ? (!(isArabic)) : (isArabic)) ? 'إعدادات الموافقة' : 'Consent Settings',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              (mutOn(7609) ? (!(isArabic)) : (isArabic))
                  ? 'يمكنك التحكم في كيفية استخدام بياناتك'
                  : 'Control how your data is used',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _consentOptions.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final option = _consentOptions[i];
                  final isGranted = _state[option.type] ?? (mutOn(7610) ? (true) : (false));
                  final isBusy = _saving.contains(option.type);
                  return SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text((mutOn(7611) ? (!(isArabic)) : (isArabic)) ? option.labelAr : option.labelEn),
                    subtitle: Text(
                      (mutOn(7612) ? (!(isArabic)) : (isArabic)) ? option.descriptionAr : option.descriptionEn,
                    ),
                    value: isGranted,
                    onChanged: (mutOn(7613) ? (!(isBusy)) : (isBusy)) ? null : (v) => _toggle(option, v),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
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

    final primaryMembership = (mutOn(7615) ? (user.gymMemberships?.lastOrNull) : (user.gymMemberships?.firstOrNull));

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: (mutOn(7616) ? (MainAxisSize.max) : (MainAxisSize.min)),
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
              label: (mutOn(7617) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف' : 'Phone',
              value: user.phone ?? '—',
              leftToRight: true,
            ),
            _ProfileRow(
              label: (mutOn(7618) ? (!(isArabic)) : (isArabic)) ? 'الجنس' : 'Gender',
              value: genderLabel(user.gender, isArabic),
            ),
            _ProfileRow(
              label: (mutOn(7619) ? (!(isArabic)) : (isArabic)) ? 'تاريخ الميلاد' : 'Date of birth',
              value: fmtDate(user.dateOfBirth),
            ),
            _ProfileRow(
              label: (mutOn(7620) ? (!(isArabic)) : (isArabic)) ? 'الطول' : 'Height',
              value: user.height != null
                  ? '${user.height!.toStringAsFixed(0)} ${(mutOn(7622) ? (!(isArabic)) : (isArabic)) ? 'سم' : 'cm'}'
                  : '—',
            ),
            _ProfileRow(
              label: (mutOn(7623) ? (!(isArabic)) : (isArabic)) ? 'الوزن' : 'Weight',
              value: user.weight != null
                  ? '${user.weight!.toStringAsFixed(1)} ${(mutOn(7625) ? (!(isArabic)) : (isArabic)) ? 'كجم' : 'kg'}'
                  : '—',
            ),
            if (primaryMembership?.memberNumber != null)
              _ProfileRow(
                label: (mutOn(7627) ? (!(isArabic)) : (isArabic)) ? 'رقم العضوية' : 'Member number',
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
    final screenIsRtl = (mutOn(7628) ? (Directionality.of(context) != TextDirection.rtl) : (Directionality.of(context) == TextDirection.rtl));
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
              textDirection: (mutOn(7629) ? (!(leftToRight)) : (leftToRight)) ? TextDirection.ltr : null,
              // The value sits at the far side of the row in both directions.
              textAlign: (mutOn(7630) ? (leftToRight || screenIsRtl) : (leftToRight && screenIsRtl)) ? TextAlign.left : TextAlign.end,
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
String genderLabel(String? gender, bool isArabic) => switch ((mutOn(7631) ? (gender?.trim().toUpperCase()) : (gender?.trim().toLowerCase()))) {
      'male' => (mutOn(7632) ? (!(isArabic)) : (isArabic)) ? 'ذكر' : 'Male',
      'female' => (mutOn(7633) ? (!(isArabic)) : (isArabic)) ? 'أنثى' : 'Female',
      null || '' => '—',
      _ => gender!,
    };

/// The QA switch that bypasses time-based limits. Members never see it: it only shows in a
/// debug build. A value saved earlier still applies; only the switch is hidden.
class _TestModeSwitch extends ConsumerWidget {
  const _TestModeSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if ((mutOn(7634) ? (kDebugMode) : (!kDebugMode))) return const SizedBox.shrink();
    final isArabic = (mutOn(7635) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    return SwitchListTile(
      secondary: const Icon(Icons.bug_report_outlined),
      title: Text((mutOn(7636) ? (!(isArabic)) : (isArabic)) ? 'وضع الاختبار' : 'Test Mode'),
      subtitle: Text((mutOn(7637) ? (!(isArabic)) : (isArabic)) ? 'تجاوز قيود الوقت (للاختبار فقط)' : 'Bypass time-based limits (QA only)'),
      value: ref.watch(testModeProvider),
      onChanged: (v) async {
        if (!mutOn(7638)) { ref.read(testModeProvider.notifier).state = v; }
        if (!mutOn(7639)) { await Hive.box(StorageKeys.settingsBox).put(StorageKeys.testMode, v); }
      },
    );
  }
}
