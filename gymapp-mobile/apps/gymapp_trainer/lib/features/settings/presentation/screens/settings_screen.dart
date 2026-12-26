import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../data/notification_prefs.dart';
import '../widgets/notification_switch.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(13308) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13309) ? (!(isArabic)) : (isArabic)) ? 'الإعدادات' : 'Settings'),
      ),
      body: TabletBody(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Language section
          _SettingsSection(
            title: (mutOn(13310) ? (!(isArabic)) : (isArabic)) ? 'اللغة' : 'Language',
            children: [
              _SettingsTile(
                icon: Icons.language,
                title: (mutOn(13311) ? (!(isArabic)) : (isArabic)) ? 'اللغة الحالية' : 'Current Language',
                subtitle: (mutOn(13312) ? (!(isArabic)) : (isArabic)) ? 'العربية' : 'English',
                trailing: Switch(
                  value: isArabic,
                  onChanged: (value) {
                    final locale =
                        (mutOn(13313) ? (!(value)) : (value)) ? const Locale('ar') : const Locale('en');
                    if (!mutOn(13314)) { ref.read(localeProvider.notifier).state = locale; }
                    final box = Hive.box(StorageKeys.settingsBox);
                    if (!mutOn(13315)) { box.put(StorageKeys.locale, locale.languageCode); }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Theme section
          _SettingsSection(
            title: (mutOn(13316) ? (!(isArabic)) : (isArabic)) ? 'المظهر' : 'Appearance',
            children: [
              _SettingsTile(
                icon: Icons.brightness_6,
                title: (mutOn(13317) ? (!(isArabic)) : (isArabic)) ? 'المظهر' : 'Theme',
                subtitle: _themeModeLabel(themeMode, isArabic),
                onTap: () => _showThemePicker(context, ref, isArabic),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Internal test mode — value comes from the gym (staff app toggles it).
          // Read-only display here; refreshing this screen re-fetches the BE flag.
          Consumer(builder: (context, ref, _) {
            final async = ref.watch(serverTestingModeProvider);
            final enabled = async.maybeWhen(
              data: (v) => v,
              orElse: () => ref.watch(testModeProvider),
            );
            // A coach only needs to know about it while the gym has it switched on.
            if ((mutOn(13318) ? (enabled) : (!enabled))) return const SizedBox.shrink();
            return _SettingsSection(
              title: (mutOn(13319) ? (!(isArabic)) : (isArabic)) ? 'وضع الاختبار' : 'Test Mode',
              children: [
                _SettingsTile(
                  icon: Icons.bug_report_outlined,
                  title: (mutOn(13320) ? (!(isArabic)) : (isArabic)) ? 'وضع الاختبار' : 'Test Mode',
                  subtitle: (mutOn(13321) ? (!(isArabic)) : (isArabic))
                      ? 'يضبطه فريق الصالة من تطبيق الموظفين'
                      : 'Controlled by gym staff app',
                  trailing: IgnorePointer(
                    child: Switch(value: enabled, onChanged: (_) {}),
                  ),
                  onTap: () => ref.invalidate(serverTestingModeProvider),
                ),
              ],
            );
          }),
          const SizedBox(height: 16),

          // Notifications section: only toggles for modules that are on.
          if ((mutOn(13322) ? (ref.watch(isFeatureEnabledProvider(
                  FeatureFlagKeys.schedulingBooking)) &&
              ref.watch(isFeatureEnabledProvider(
                  FeatureFlagKeys.communicationChat))) : (ref.watch(isFeatureEnabledProvider(
                  FeatureFlagKeys.schedulingBooking)) ||
              ref.watch(isFeatureEnabledProvider(
                  FeatureFlagKeys.communicationChat))))) ...[
            _SettingsSection(
              title: (mutOn(13323) ? (!(isArabic)) : (isArabic)) ? 'الإشعارات' : 'Notifications',
              children: [
                if ((mutOn(13324) ? (!(ref.watch(isFeatureEnabledProvider(
                    FeatureFlagKeys.schedulingBooking)))) : (ref.watch(isFeatureEnabledProvider(
                    FeatureFlagKeys.schedulingBooking)))))
                  _SettingsTile(
                    icon: Icons.notifications_outlined,
                    title: (mutOn(13325) ? (!(isArabic)) : (isArabic)) ? 'إشعارات الحجز' : 'Booking Notifications',
                    subtitle: (mutOn(13326) ? (!(isArabic)) : (isArabic))
                        ? 'تلقي إشعارات الحجوزات الجديدة'
                        : 'Get notified about new bookings',
                    trailing: const NotificationSwitch(kind: CoachNotification.bookings),
                  ),
                if ((mutOn(13327) ? (!(ref.watch(isFeatureEnabledProvider(
                    FeatureFlagKeys.communicationChat)))) : (ref.watch(isFeatureEnabledProvider(
                    FeatureFlagKeys.communicationChat)))))
                  _SettingsTile(
                    icon: Icons.message_outlined,
                    title:
                        (mutOn(13328) ? (!(isArabic)) : (isArabic)) ? 'إشعارات الرسائل' : 'Message Notifications',
                    subtitle: (mutOn(13329) ? (!(isArabic)) : (isArabic))
                        ? 'تلقي إشعارات الرسائل الجديدة'
                        : 'Get notified about new messages',
                    trailing: const NotificationSwitch(kind: CoachNotification.messages),
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],

          // Privacy section (PDPL)
          _SettingsSection(
            title: (mutOn(13330) ? (!(isArabic)) : (isArabic)) ? 'الخصوصية والبيانات' : 'Privacy & Data',
            children: [
              _SettingsTile(
                icon: Icons.download_outlined,
                title: (mutOn(13331) ? (!(isArabic)) : (isArabic)) ? 'تنزيل بياناتي' : 'Download My Data',
                subtitle: (mutOn(13332) ? (!(isArabic)) : (isArabic))
                    ? 'تصدير نسخة من بياناتك'
                    : 'Export a copy of your data',
                onTap: () => _requestDataExport(context, ref, isArabic),
              ),
              _SettingsTile(
                icon: Icons.delete_forever_outlined,
                title: (mutOn(13333) ? (!(isArabic)) : (isArabic)) ? 'حذف الحساب' : 'Delete Account',
                subtitle: (mutOn(13334) ? (!(isArabic)) : (isArabic))
                    ? 'حذف حسابك نهائيًا'
                    : 'Permanently delete your account',
                titleColor: AppColors.error,
                onTap: () => _confirmDeleteAccount(context, ref, isArabic),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Logout
          AppButton.outlined(
            text: (mutOn(13335) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الخروج' : 'Sign Out',
            onPressed: () => _confirmLogout(context, ref, isArabic),
          ),
        ],
      )),
    );
  }

  String _themeModeLabel(ThemeMode mode, bool isArabic) {
    switch (mode) {
      case ThemeMode.light:
        return (mutOn(13336) ? (!(isArabic)) : (isArabic)) ? 'فاتح' : 'Light';
      case ThemeMode.dark:
        return (mutOn(13337) ? (!(isArabic)) : (isArabic)) ? 'داكن' : 'Dark';
      default:
        return (mutOn(13338) ? (!(isArabic)) : (isArabic)) ? 'تلقائي' : 'System';
    }
  }

  void _showThemePicker(BuildContext context, WidgetRef ref, bool isArabic) {
    if (!mutOn(13339)) { showModalBottomSheet(
      context: context,
      // SafeArea: keeps the last choice above the phone's home bar.
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: (mutOn(13340) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            ListTile(
              leading: const Icon(Icons.brightness_5),
              title: Text((mutOn(13341) ? (!(isArabic)) : (isArabic)) ? 'فاتح' : 'Light'),
              onTap: () {
                if (!mutOn(13342)) { ref.read(themeModeProvider.notifier).state = ThemeMode.light; }
                if (!mutOn(13343)) { Hive.box(StorageKeys.settingsBox)
                    .put(StorageKeys.themeMode, 'light'); }
                if (!mutOn(13344)) { Navigator.pop(ctx); }
              },
            ),
            ListTile(
              leading: const Icon(Icons.brightness_3),
              title: Text((mutOn(13345) ? (!(isArabic)) : (isArabic)) ? 'داكن' : 'Dark'),
              onTap: () {
                if (!mutOn(13346)) { ref.read(themeModeProvider.notifier).state = ThemeMode.dark; }
                if (!mutOn(13347)) { Hive.box(StorageKeys.settingsBox)
                    .put(StorageKeys.themeMode, 'dark'); }
                if (!mutOn(13348)) { Navigator.pop(ctx); }
              },
            ),
            ListTile(
              leading: const Icon(Icons.brightness_auto),
              title: Text((mutOn(13349) ? (!(isArabic)) : (isArabic)) ? 'تلقائي' : 'System'),
              onTap: () {
                if (!mutOn(13350)) { ref.read(themeModeProvider.notifier).state = ThemeMode.system; }
                if (!mutOn(13351)) { Hive.box(StorageKeys.settingsBox)
                    .put(StorageKeys.themeMode, 'system'); }
                if (!mutOn(13352)) { Navigator.pop(ctx); }
              },
            ),
          ],
        ),
      ),
    ); }
  }

  Future<void> _requestDataExport(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(13353)) { await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.myData,
        parser: (data) => data is Map<String, dynamic> ? data : {},
      ); }
      if ((mutOn(13355) ? (!(context.mounted)) : (context.mounted))) {
        if (!mutOn(13356)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text((mutOn(13357) ? (!(isArabic)) : (isArabic))
                ? 'سيتم إرسال بياناتك عبر البريد الإلكتروني'
                : 'Your data will be sent via email'),
          ),
        ); }
      }
    } catch (e) {
      if ((mutOn(13358) ? (!(context.mounted)) : (context.mounted))) {
        if (!mutOn(13359)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e)))); }
      }
    }
  }

  Future<void> _confirmDeleteAccount(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(13360) ? (!(isArabic)) : (isArabic)) ? 'حذف الحساب' : 'Delete Account'),
        content: Text(
          (mutOn(13361) ? (!(isArabic)) : (isArabic))
              ? 'هل أنت متأكد؟ سيتم حذف جميع بياناتك نهائيًا.'
              : 'Are you sure? All your data will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13362) ? (true) : (false))),
            child: Text((mutOn(13363) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, (mutOn(13364) ? (false) : (true))),
            child: Text((mutOn(13365) ? (!(isArabic)) : (isArabic)) ? 'حذف نهائيًا' : 'Delete Permanently'),
          ),
        ],
      ),
    );

    if ((mutOn(13366) ? (confirmed != true) : (confirmed == (mutOn(13367) ? (false) : (true))))) {
      final apiClient = ref.read(apiClientProvider);
      try {
        if (!mutOn(13368)) { await apiClient.delete(ApiEndpoints.deleteAccount); }
        if (!mutOn(13369)) { await ref.read(authProvider.notifier).logout(); }
      } catch (e) {
        if ((mutOn(13370) ? (!(context.mounted)) : (context.mounted))) {
          if (!mutOn(13371)) { ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(failureOf(context, e)))); }
        }
      }
    }
  }

  Future<void> _confirmLogout(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(13372) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الخروج' : 'Sign Out'),
        content: Text(
          (mutOn(13373) ? (!(isArabic)) : (isArabic))
              ? 'هل تريد تسجيل الخروج؟'
              : 'Are you sure you want to sign out?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13374) ? (true) : (false))),
            child: Text((mutOn(13375) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13376) ? (false) : (true))),
            child: Text((mutOn(13377) ? (!(isArabic)) : (isArabic)) ? 'نعم' : 'Yes'),
          ),
        ],
      ),
    );
    if ((mutOn(13378) ? (confirmed != true) : (confirmed == (mutOn(13379) ? (false) : (true))))) {
      if (!mutOn(13380)) { await ref.read(authProvider.notifier).logout(); }
    }
  }
}

class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SettingsSection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 8, start: 4),
          child: Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Card(
          child: Column(
            children: children,
          ),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;

  const _SettingsTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.titleColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(icon, color: titleColor ?? theme.colorScheme.primary),
      title: Text(
        title,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
          color: titleColor,
        ),
      ),
      subtitle: subtitle != null
          ? Text(subtitle!, style: theme.textTheme.bodySmall)
          : null,
      trailing:
          trailing ?? (onTap != null ? const Icon(Icons.chevron_right) : null),
      onTap: onTap,
    );
  }
}
