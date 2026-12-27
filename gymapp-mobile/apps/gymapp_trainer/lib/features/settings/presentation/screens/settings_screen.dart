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
    final isArabic = (mutOn(13815) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13816) ? (!(isArabic)) : (isArabic)) ? 'الإعدادات' : 'Settings'),
      ),
      body: TabletBody(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Language section
          _SettingsSection(
            title: (mutOn(13817) ? (!(isArabic)) : (isArabic)) ? 'اللغة' : 'Language',
            children: [
              _SettingsTile(
                icon: Icons.language,
                title: (mutOn(13818) ? (!(isArabic)) : (isArabic)) ? 'اللغة الحالية' : 'Current Language',
                subtitle: (mutOn(13819) ? (!(isArabic)) : (isArabic)) ? 'العربية' : 'English',
                trailing: Switch(
                  value: isArabic,
                  onChanged: (value) {
                    final locale =
                        (mutOn(13820) ? (!(value)) : (value)) ? const Locale('ar') : const Locale('en');
                    if (!mutOn(13821)) { ref.read(localeProvider.notifier).state = locale; }
                    final box = Hive.box(StorageKeys.settingsBox);
                    if (!mutOn(13822)) { box.put(StorageKeys.locale, locale.languageCode); }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Theme section
          _SettingsSection(
            title: (mutOn(13823) ? (!(isArabic)) : (isArabic)) ? 'المظهر' : 'Appearance',
            children: [
              _SettingsTile(
                icon: Icons.brightness_6,
                title: (mutOn(13824) ? (!(isArabic)) : (isArabic)) ? 'المظهر' : 'Theme',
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
            if ((mutOn(13825) ? (enabled) : (!enabled))) return const SizedBox.shrink();
            return _SettingsSection(
              title: (mutOn(13826) ? (!(isArabic)) : (isArabic)) ? 'وضع الاختبار' : 'Test Mode',
              children: [
                _SettingsTile(
                  icon: Icons.bug_report_outlined,
                  title: (mutOn(13827) ? (!(isArabic)) : (isArabic)) ? 'وضع الاختبار' : 'Test Mode',
                  subtitle: (mutOn(13828) ? (!(isArabic)) : (isArabic))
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
          if ((mutOn(13829) ? (ref.watch(isFeatureEnabledProvider(
                  FeatureFlagKeys.schedulingBooking)) &&
              ref.watch(isFeatureEnabledProvider(
                  FeatureFlagKeys.communicationChat))) : (ref.watch(isFeatureEnabledProvider(
                  FeatureFlagKeys.schedulingBooking)) ||
              ref.watch(isFeatureEnabledProvider(
                  FeatureFlagKeys.communicationChat))))) ...[
            _SettingsSection(
              title: (mutOn(13830) ? (!(isArabic)) : (isArabic)) ? 'الإشعارات' : 'Notifications',
              children: [
                if ((mutOn(13831) ? (!(ref.watch(isFeatureEnabledProvider(
                    FeatureFlagKeys.schedulingBooking)))) : (ref.watch(isFeatureEnabledProvider(
                    FeatureFlagKeys.schedulingBooking)))))
                  _SettingsTile(
                    icon: Icons.notifications_outlined,
                    title: (mutOn(13832) ? (!(isArabic)) : (isArabic)) ? 'إشعارات الحجز' : 'Booking Notifications',
                    subtitle: (mutOn(13833) ? (!(isArabic)) : (isArabic))
                        ? 'تلقي إشعارات الحجوزات الجديدة'
                        : 'Get notified about new bookings',
                    trailing: const NotificationSwitch(kind: CoachNotification.bookings),
                  ),
                if ((mutOn(13834) ? (!(ref.watch(isFeatureEnabledProvider(
                    FeatureFlagKeys.communicationChat)))) : (ref.watch(isFeatureEnabledProvider(
                    FeatureFlagKeys.communicationChat)))))
                  _SettingsTile(
                    icon: Icons.message_outlined,
                    title:
                        (mutOn(13835) ? (!(isArabic)) : (isArabic)) ? 'إشعارات الرسائل' : 'Message Notifications',
                    subtitle: (mutOn(13836) ? (!(isArabic)) : (isArabic))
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
            title: (mutOn(13837) ? (!(isArabic)) : (isArabic)) ? 'الخصوصية والبيانات' : 'Privacy & Data',
            children: [
              _SettingsTile(
                icon: Icons.download_outlined,
                title: (mutOn(13838) ? (!(isArabic)) : (isArabic)) ? 'تنزيل بياناتي' : 'Download My Data',
                subtitle: (mutOn(13839) ? (!(isArabic)) : (isArabic))
                    ? 'تصدير نسخة من بياناتك'
                    : 'Export a copy of your data',
                onTap: () => _requestDataExport(context, ref),
              ),
              _SettingsTile(
                icon: Icons.delete_forever_outlined,
                title: (mutOn(13840) ? (!(isArabic)) : (isArabic)) ? 'حذف الحساب' : 'Delete Account',
                subtitle: (mutOn(13841) ? (!(isArabic)) : (isArabic))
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
            text: (mutOn(13842) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الخروج' : 'Sign Out',
            onPressed: () => _confirmLogout(context, ref, isArabic),
          ),
        ],
      )),
    );
  }

  String _themeModeLabel(ThemeMode mode, bool isArabic) {
    switch (mode) {
      case ThemeMode.light:
        return (mutOn(13843) ? (!(isArabic)) : (isArabic)) ? 'فاتح' : 'Light';
      case ThemeMode.dark:
        return (mutOn(13844) ? (!(isArabic)) : (isArabic)) ? 'داكن' : 'Dark';
      default:
        return (mutOn(13845) ? (!(isArabic)) : (isArabic)) ? 'تلقائي' : 'System';
    }
  }

  void _showThemePicker(BuildContext context, WidgetRef ref, bool isArabic) {
    if (!mutOn(13846)) { showModalBottomSheet(
      context: context,
      // SafeArea: keeps the last choice above the phone's home bar.
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: (mutOn(13847) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            ListTile(
              leading: const Icon(Icons.brightness_5),
              title: Text((mutOn(13848) ? (!(isArabic)) : (isArabic)) ? 'فاتح' : 'Light'),
              onTap: () {
                if (!mutOn(13849)) { ref.read(themeModeProvider.notifier).state = ThemeMode.light; }
                if (!mutOn(13850)) { Hive.box(StorageKeys.settingsBox)
                    .put(StorageKeys.themeMode, 'light'); }
                if (!mutOn(13851)) { Navigator.pop(ctx); }
              },
            ),
            ListTile(
              leading: const Icon(Icons.brightness_3),
              title: Text((mutOn(13852) ? (!(isArabic)) : (isArabic)) ? 'داكن' : 'Dark'),
              onTap: () {
                if (!mutOn(13853)) { ref.read(themeModeProvider.notifier).state = ThemeMode.dark; }
                if (!mutOn(13854)) { Hive.box(StorageKeys.settingsBox)
                    .put(StorageKeys.themeMode, 'dark'); }
                if (!mutOn(13855)) { Navigator.pop(ctx); }
              },
            ),
            ListTile(
              leading: const Icon(Icons.brightness_auto),
              title: Text((mutOn(13856) ? (!(isArabic)) : (isArabic)) ? 'تلقائي' : 'System'),
              onTap: () {
                if (!mutOn(13857)) { ref.read(themeModeProvider.notifier).state = ThemeMode.system; }
                if (!mutOn(13858)) { Hive.box(StorageKeys.settingsBox)
                    .put(StorageKeys.themeMode, 'system'); }
                if (!mutOn(13859)) { Navigator.pop(ctx); }
              },
            ),
          ],
        ),
      ),
    ); }
  }

  Future<void> _requestDataExport(BuildContext context, WidgetRef ref) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      final export = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.myData,
        parser: (data) => Map<String, dynamic>.from(data as Map),
      );
      if ((mutOn(13860) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(13861)) { await SharedFile.myData(export).share(context); }
    } catch (e) {
      if ((mutOn(13862) ? (!(context.mounted)) : (context.mounted))) {
        if (!mutOn(13863)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e)))); }
      }
    }
  }

  Future<void> _confirmDeleteAccount(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(13864) ? (!(isArabic)) : (isArabic)) ? 'حذف الحساب' : 'Delete Account'),
        content: Text(
          (mutOn(13865) ? (!(isArabic)) : (isArabic))
              ? 'حسابك هيتقفل دلوقتي ومش هينفع ترجعه. لو عايز بياناتك القديمة تتمسح كمان، اطلب ده من الجيم. متأكد؟'
              : 'Your account closes now and cannot be opened again. To have your old data erased as well, ask the gym. Are you sure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13866) ? (true) : (false))),
            child: Text((mutOn(13867) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, (mutOn(13868) ? (false) : (true))),
            child: Text((mutOn(13869) ? (!(isArabic)) : (isArabic)) ? 'حذف نهائيًا' : 'Delete Permanently'),
          ),
        ],
      ),
    );

    if ((mutOn(13870) ? (confirmed != true) : (confirmed == (mutOn(13871) ? (false) : (true))))) {
      final apiClient = ref.read(apiClientProvider);
      try {
        if (!mutOn(13872)) { await apiClient.delete(ApiEndpoints.deleteAccount); }
        if (!mutOn(13873)) { await ref.read(authProvider.notifier).logout(); }
      } catch (e) {
        if ((mutOn(13874) ? (!(context.mounted)) : (context.mounted))) {
          if (!mutOn(13875)) { ScaffoldMessenger.of(context)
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
        title: Text((mutOn(13876) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الخروج' : 'Sign Out'),
        content: Text(
          (mutOn(13877) ? (!(isArabic)) : (isArabic))
              ? 'هل تريد تسجيل الخروج؟'
              : 'Are you sure you want to sign out?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13878) ? (true) : (false))),
            child: Text((mutOn(13879) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, (mutOn(13880) ? (false) : (true))),
            child: Text((mutOn(13881) ? (!(isArabic)) : (isArabic)) ? 'نعم' : 'Yes'),
          ),
        ],
      ),
    );
    if ((mutOn(13882) ? (confirmed != true) : (confirmed == (mutOn(13883) ? (false) : (true))))) {
      if (!mutOn(13884)) { await ref.read(authProvider.notifier).logout(); }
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
