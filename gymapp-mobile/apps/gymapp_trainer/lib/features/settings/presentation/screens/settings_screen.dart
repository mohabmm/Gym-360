import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../data/notification_prefs.dart';
import '../widgets/notification_switch.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Widget _changePassword(BuildContext context, WidgetRef ref) => _SettingsTile(
        icon: Icons.lock_outline,
        title: changePasswordTitle(isArabic: Localizations.localeOf(context).languageCode == 'ar'),
        onTap: () => changeMyPassword(context, ref.read(apiClientProvider).changePassword),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'الإعدادات' : 'Settings'),
      ),
      body: TabletBody(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Language section
          _SettingsSection(
            title: isArabic ? 'اللغة' : 'Language',
            children: [
              _SettingsTile(
                icon: Icons.language,
                title: isArabic ? 'اللغة الحالية' : 'Current Language',
                subtitle: isArabic ? 'العربية' : 'English',
                trailing: Switch(
                  value: isArabic,
                  onChanged: (value) {
                    final locale =
                        value ? const Locale('ar') : const Locale('en');
                    ref.read(localeProvider.notifier).state = locale;
                    final box = Hive.box(StorageKeys.settingsBox);
                    box.put(StorageKeys.locale, locale.languageCode);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Theme section
          _SettingsSection(
            title: isArabic ? 'المظهر' : 'Appearance',
            children: [
              _SettingsTile(
                icon: Icons.brightness_6,
                title: isArabic ? 'المظهر' : 'Theme',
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
            if (!enabled) return const SizedBox.shrink();
            return _SettingsSection(
              title: isArabic ? 'وضع الاختبار' : 'Test Mode',
              children: [
                _SettingsTile(
                  icon: Icons.bug_report_outlined,
                  title: isArabic ? 'وضع الاختبار' : 'Test Mode',
                  subtitle: isArabic ? 'يضبطه فريق الجيم من تطبيق الموظفين' : 'Controlled by gym staff app',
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
          if (ref.watch(isFeatureEnabledProvider(
                  FeatureFlagKeys.schedulingBooking)) ||
              ref.watch(isFeatureEnabledProvider(
                  FeatureFlagKeys.communicationChat))) ...[
            _SettingsSection(
              title: isArabic ? 'الإشعارات' : 'Notifications',
              children: [
                if (ref.watch(isFeatureEnabledProvider(
                    FeatureFlagKeys.schedulingBooking)))
                  _SettingsTile(
                    icon: Icons.notifications_outlined,
                    title: isArabic ? 'إشعارات الحجز' : 'Booking Notifications',
                    subtitle: isArabic
                        ? 'تلقي إشعارات الحجوزات الجديدة'
                        : 'Get notified about new bookings',
                    trailing: const NotificationSwitch(kind: CoachNotification.bookings),
                  ),
                if (ref.watch(isFeatureEnabledProvider(
                    FeatureFlagKeys.communicationChat)))
                  _SettingsTile(
                    icon: Icons.message_outlined,
                    title:
                        isArabic ? 'إشعارات الرسائل' : 'Message Notifications',
                    subtitle: isArabic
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
            title: isArabic ? 'الخصوصية والبيانات' : 'Privacy & Data',
            children: [
              _changePassword(context, ref),
              _SettingsTile(
                icon: Icons.download_outlined,
                title: isArabic ? 'تنزيل بياناتي' : 'Download My Data',
                subtitle: isArabic
                    ? 'تصدير نسخة من بياناتك'
                    : 'Export a copy of your data',
                onTap: () => _requestDataExport(context, ref),
              ),
              _SettingsTile(
                icon: Icons.delete_forever_outlined,
                title: isArabic ? 'حذف الحساب' : 'Delete Account',
                subtitle: isArabic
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
            text: isArabic ? 'تسجيل الخروج' : 'Sign Out',
            onPressed: () => _confirmLogout(context, ref, isArabic),
          ),
        ],
      )),
    );
  }

  String _themeModeLabel(ThemeMode mode, bool isArabic) {
    switch (mode) {
      case ThemeMode.light:
        return isArabic ? 'فاتح' : 'Light';
      case ThemeMode.dark:
        return isArabic ? 'داكن' : 'Dark';
      default:
        return isArabic ? 'تلقائي' : 'System';
    }
  }

  void _showThemePicker(BuildContext context, WidgetRef ref, bool isArabic) {
    showModalBottomSheet(
      context: context,
      // SafeArea: keeps the last choice above the phone's home bar.
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.brightness_5),
              title: Text(isArabic ? 'فاتح' : 'Light'),
              onTap: () {
                ref.read(themeModeProvider.notifier).state = ThemeMode.light;
                Hive.box(StorageKeys.settingsBox)
                    .put(StorageKeys.themeMode, 'light');
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.brightness_3),
              title: Text(isArabic ? 'داكن' : 'Dark'),
              onTap: () {
                ref.read(themeModeProvider.notifier).state = ThemeMode.dark;
                Hive.box(StorageKeys.settingsBox)
                    .put(StorageKeys.themeMode, 'dark');
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.brightness_auto),
              title: Text(isArabic ? 'تلقائي' : 'System'),
              onTap: () {
                ref.read(themeModeProvider.notifier).state = ThemeMode.system;
                Hive.box(StorageKeys.settingsBox)
                    .put(StorageKeys.themeMode, 'system');
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _requestDataExport(BuildContext context, WidgetRef ref) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      final export = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.myData,
        parser: (data) => Map<String, dynamic>.from(data as Map),
      );
      if (context.mounted) await SharedFile.myData(export).share(context);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e))));
      }
    }
  }

  Future<void> _confirmDeleteAccount(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isArabic ? 'حذف الحساب' : 'Delete Account'),
        content: Text(
          isArabic
              ? 'حسابك هيتقفل دلوقتي ومش هينفع ترجعه. لو عايز بياناتك القديمة تتمسح كمان، اطلب ده من الجيم. متأكد؟'
              : 'Your account closes now and cannot be opened again. To have your old data erased as well, ask the gym. Are you sure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isArabic ? 'حذف نهائيًا' : 'Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final apiClient = ref.read(apiClientProvider);
      try {
        await apiClient.delete(ApiEndpoints.deleteAccount);
        await ref.read(authProvider.notifier).logout();
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(failureOf(context, e))));
        }
      }
    }
  }

  Future<void> _confirmLogout(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isArabic ? 'تسجيل الخروج' : 'Sign Out'),
        content: Text(
          isArabic
              ? 'هل تريد تسجيل الخروج؟'
              : 'Are you sure you want to sign out?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isArabic ? 'نعم' : 'Yes'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authProvider.notifier).logout();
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
