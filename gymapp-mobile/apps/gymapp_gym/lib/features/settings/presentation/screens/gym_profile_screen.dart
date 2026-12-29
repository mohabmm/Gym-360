import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../../core/staff_passwords.dart';
import '../widgets/look_and_language.dart';

class GymProfileScreen extends ConsumerWidget {
  const GymProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gym = ref.watch(activeGymProvider);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final apiClient = ref.read(apiClientProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'الإعدادات' : 'Settings'),
      ),
      body: TabletBody(child: gym.when(
        data: (g) {
          if (g == null) {
            return _noGym(context, ref, isArabic);
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _gymCard(context, g),
              const SizedBox(height: 16),
              ..._gymSettings(context, ref, isArabic),
              const SizedBox(height: 16),
              const LookAndLanguage(),
              const _ChangePasswordTile(),
              PdplSettingsSection(
                apiClient: apiClient,
                onAfterDeletion: () async {
                  await ref.read(authProvider.notifier).logout();
                  if (context.mounted) context.go(RoutePaths.login);
                },
              ),
              const SizedBox(height: 16),
              _signOut(context, ref, isArabic),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: isArabic ? 'خطأ في التحميل' : 'Error loading gym',
          onRetry: () => ref.invalidate(activeGymProvider),
        ),
      )),
    );
  }

  /// No gym to show. Keep sign-out reachable so the user is never stuck in the app.
  Widget _noGym(BuildContext context, WidgetRef ref, bool isArabic) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 48),
        // A linked gym that failed to load also comes back as null.
        if (ref.watch(currentGymIdProvider).isEmpty)
          _NotLinkedNotice(isArabic: isArabic)
        else
          AppErrorWidget(
            message: isArabic ? 'خطأ في التحميل' : 'Error loading gym',
            onRetry: () => ref.invalidate(activeGymProvider),
          ),
        const SizedBox(height: 32),
        const _ChangePasswordTile(),
        _signOut(context, ref, isArabic),
        const LookAndLanguage(),
      ],
    );
  }

  Widget _signOut(BuildContext context, WidgetRef ref, bool isArabic) =>
      _SettingsTile(
        icon: Icons.logout,
        title: isArabic ? 'تسجيل الخروج' : 'Sign Out',
        iconColor: AppColors.error,
        titleColor: AppColors.error,
        onTap: () => _confirmLogout(context, ref, isArabic),
      );

  Widget _gymCard(BuildContext context, GymModel g) =>
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AvatarWidget(
                  imageUrl: g.branding?.logoUrl,
                  name: g.name,
                  size: 64,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        g.name,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (g.phone != null) PhoneText(g.phone!),
                      if (g.email != null) Text(g.email!),
                    ],
                  ),
                ),
              ],
            ),
            if (_addressText(g.address) case final address?) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.location_on, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(address),
                  ),
                ],
              ),
            ],
          ],
        ),
      );

  /// What this person may change of the gym, in a gym that has it.
  List<Widget> _gymSettings(BuildContext context, WidgetRef ref, bool isArabic) {
    String t(String arabic, String english) => isArabic ? arabic : english;
    final auth = ref.watch(authProvider).valueOrNull;
    final flags = ref.watch(featureFlagsProvider);
    bool can(StaffPermission permission, [String? feature]) =>
        (auth?.hasPermission(permission) ?? false) && (feature == null || flags.isEnabled(feature));
    return [
      if (can(StaffPermission.editGymProfile))
        _SettingsTile(
          icon: Icons.edit_outlined,
          title: t('اسم الجيم ورقمه وعنوانه', 'Gym name, phone and address'),
          onTap: () => context.push(RoutePaths.editGym),
        ),
      if (can(StaffPermission.editBranding, FeatureFlagKeys.gymBranding))
        _SettingsTile(
          icon: Icons.palette_outlined,
          title: t('العلامة التجارية', 'Branding'),
          onTap: () => context.push(RoutePaths.branding),
        ),
      if (can(StaffPermission.editAmenities))
        _SettingsTile(
          icon: Icons.hotel_outlined,
          title: t('مرافق الجيم', 'Gym Amenities'),
          onTap: () => context.push(RoutePaths.amenities),
        ),
      if (can(StaffPermission.editSessionPolicies, FeatureFlagKeys.schedulingBooking))
        _SettingsTile(
          icon: Icons.policy_outlined,
          title: t('سياسات الحصص', 'Session Policies'),
          onTap: () => context.push(RoutePaths.sessionPolicies),
        ),
      if (can(StaffPermission.editSections))
        _SettingsTile(
          icon: Icons.meeting_room_outlined,
          title: t('أقسام الجيم', 'Gym Sections'),
          onTap: () => context.push(RoutePaths.gymSections),
        ),
      if (can(StaffPermission.editSeasonalHours))
        _SettingsTile(
          icon: Icons.wb_sunny_outlined,
          title: t('ساعات موسمية', 'Seasonal Hours'),
          onTap: () => context.push(RoutePaths.seasonalHours),
        ),
      _SettingsTile(
        icon: Icons.notifications_outlined,
        title: t('إعدادات الإشعارات', 'Notification Settings'),
        onTap: () => context.push(RoutePaths.notificationSettings),
      ),
      if (can(StaffPermission.editGymProfile, FeatureFlagKeys.gymAttendance))
        _SettingsTile(
          icon: Icons.lock_outline,
          title: t('رقم PIN الكيوسك', 'Kiosk PIN'),
          onTap: () => context.push(RoutePaths.kioskPin),
        ),
      if (can(StaffPermission.editGymProfile, FeatureFlagKeys.schedulingBooking))
        _SettingsTile(
          icon: Icons.bug_report_outlined,
          title: t('وضع الاختبار', 'Testing Mode'),
          onTap: () => context.push(RoutePaths.testingMode),
        ),
    ];
  }

  Future<void> _confirmLogout(
    BuildContext context,
    WidgetRef ref,
    bool isArabic,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isArabic ? 'تسجيل الخروج' : 'Sign Out'),
        content: Text(isArabic
            ? 'هل تريد تسجيل الخروج من الحساب؟'
            : 'Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              isArabic ? 'خروج' : 'Sign Out',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    await ref.read(authProvider.notifier).logout();
    if (context.mounted) context.go(RoutePaths.login);
  }
}

/// What an account that belongs to no gym is told.
class _NotLinkedNotice extends StatelessWidget {
  final bool isArabic;

  const _NotLinkedNotice({required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Icon(Icons.store_mall_directory_outlined, size: 56, color: theme.colorScheme.outline),
        const SizedBox(height: 16),
        Text(
          isArabic ? 'هذا الحساب غير مرتبط بجيم' : 'This account is not linked to a gym',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          isArabic
              ? 'اطلب من مالك الجيم اضافتك كموظف ثم سجل الدخول مرة أخرى.'
              : 'Ask the gym owner to add you as staff, then sign in again.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }
}

/// Everybody at the desk changes their own, whatever their role.
class _ChangePasswordTile extends ConsumerWidget {
  const _ChangePasswordTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) => _SettingsTile(
        icon: Icons.key_outlined,
        title: changePasswordTitle(isArabic: Localizations.localeOf(context).languageCode == 'ar'),
        onTap: () => changeMyPassword(
          context,
          ref.read(apiClientProvider).changePassword,
          helper: passwordHelperOf(ref.read(authProvider).valueOrNull?.staffRole),
        ),
      );
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Color? iconColor;
  final Color? titleColor;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.iconColor,
    this.titleColor,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: titleColor,
                  ),
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

/// Street and city; null when the gym has none. The server keeps "TBD" for a new gym until somebody
/// writes its address: its city is made up too.
String? _addressText(AddressModel address) {
  final parts = [address.street, address.city].nonNulls;
  return parts.isEmpty || address.street == 'TBD' ? null : parts.join(', ');
}
