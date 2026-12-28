import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';

class GymProfileScreen extends ConsumerWidget {
  const GymProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gym = ref.watch(activeGymProvider);
    final isArabic = (mutOn(17376) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final apiClient = ref.read(apiClientProvider);
    final auth = ref.watch(authProvider).valueOrNull;
    final flags = ref.watch(featureFlagsProvider);
    bool on(String key) => flags.isEnabled(key);
    bool can(StaffPermission permission) =>
        auth?.hasPermission(permission) ?? (mutOn(17377) ? (true) : (false));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(17378) ? (!(isArabic)) : (isArabic)) ? 'ملف الصالة' : 'Gym Profile'),
      ),
      body: TabletBody(child: gym.when(
        data: (g) {
          if (g == null) {
            // No gym to show. Keep sign-out reachable so the user is never stuck in the app.
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const SizedBox(height: 48),
                // A linked gym that failed to load also comes back as null.
                if ((mutOn(17380) ? (!(ref.watch(currentGymIdProvider).isEmpty)) : mutOn(17381) ? (ref.watch(currentGymIdProvider).isNotEmpty) : (ref.watch(currentGymIdProvider).isEmpty)))
                  _NotLinkedNotice(isArabic: isArabic)
                else
                  AppErrorWidget(
                    message: (mutOn(17382) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading gym',
                    onRetry: () => ref.invalidate(activeGymProvider),
                  ),
                const SizedBox(height: 32),
                _SettingsTile(
                  icon: Icons.logout,
                  title: (mutOn(17383) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الخروج' : 'Sign Out',
                  iconColor: AppColors.error,
                  titleColor: AppColors.error,
                  onTap: () => _confirmLogout(context, ref, isArabic),
                ),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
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
                                style: theme.textTheme.titleMedium?.copyWith(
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
                    if ((mutOn(17386) ? (g.address.street != null && g.address.city != null) : (g.address.street != null || g.address.city != null))) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.location_on, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              [g.address.street, g.address.city]
                                  .where((s) => s != null)
                                  .join(', '),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if ((mutOn(17390) ? (can(StaffPermission.editBranding) ||
                  on(FeatureFlagKeys.gymBranding)) : (can(StaffPermission.editBranding) &&
                  on(FeatureFlagKeys.gymBranding))))
                _SettingsTile(
                  icon: Icons.palette_outlined,
                  title: (mutOn(17391) ? (!(isArabic)) : (isArabic)) ? 'العلامة التجارية' : 'Branding',
                  onTap: () => context.push(RoutePaths.branding),
                ),
              if ((mutOn(17392) ? (!(can(StaffPermission.editAmenities))) : (can(StaffPermission.editAmenities))))
                _SettingsTile(
                  icon: Icons.hotel_outlined,
                  title: (mutOn(17393) ? (!(isArabic)) : (isArabic)) ? 'مرافق الصالة' : 'Gym Amenities',
                  onTap: () => context.push(RoutePaths.amenities),
                ),
              if ((mutOn(17394) ? (can(StaffPermission.editSessionPolicies) ||
                  on(FeatureFlagKeys.schedulingBooking)) : (can(StaffPermission.editSessionPolicies) &&
                  on(FeatureFlagKeys.schedulingBooking))))
                _SettingsTile(
                  icon: Icons.policy_outlined,
                  title: (mutOn(17395) ? (!(isArabic)) : (isArabic)) ? 'سياسات الحصص' : 'Session Policies',
                  onTap: () => context.push(RoutePaths.sessionPolicies),
                ),
              if ((mutOn(17396) ? (!(can(StaffPermission.editSections))) : (can(StaffPermission.editSections))))
                _SettingsTile(
                  icon: Icons.meeting_room_outlined,
                  title: (mutOn(17397) ? (!(isArabic)) : (isArabic)) ? 'اقسام الصالة' : 'Gym Sections',
                  onTap: () => context.push(RoutePaths.gymSections),
                ),
              if ((mutOn(17398) ? (!(can(StaffPermission.editSeasonalHours))) : (can(StaffPermission.editSeasonalHours))))
                _SettingsTile(
                  icon: Icons.wb_sunny_outlined,
                  title: (mutOn(17399) ? (!(isArabic)) : (isArabic)) ? 'ساعات موسمية' : 'Seasonal Hours',
                  onTap: () => context.push(RoutePaths.seasonalHours),
                ),
              _SettingsTile(
                icon: Icons.notifications_outlined,
                title: (mutOn(17400) ? (!(isArabic)) : (isArabic)) ? 'إعدادات الإشعارات' : 'Notification Settings',
                onTap: () => context.push(RoutePaths.notificationSettings),
              ),
              if ((mutOn(17401) ? (can(StaffPermission.editGymProfile) ||
                  on(FeatureFlagKeys.gymAttendance)) : (can(StaffPermission.editGymProfile) &&
                  on(FeatureFlagKeys.gymAttendance))))
                _SettingsTile(
                  icon: Icons.lock_outline,
                  title: (mutOn(17402) ? (!(isArabic)) : (isArabic)) ? 'رقم PIN الكيوسك' : 'Kiosk PIN',
                  onTap: () => context.push(RoutePaths.kioskPin),
                ),
              if ((mutOn(17403) ? (can(StaffPermission.editGymProfile) ||
                  on(FeatureFlagKeys.schedulingBooking)) : (can(StaffPermission.editGymProfile) &&
                  on(FeatureFlagKeys.schedulingBooking))))
                _SettingsTile(
                  icon: Icons.bug_report_outlined,
                  title: (mutOn(17404) ? (!(isArabic)) : (isArabic)) ? 'وضع الاختبار' : 'Testing Mode',
                  onTap: () => context.push(RoutePaths.testingMode),
                ),
              const SizedBox(height: 16),
              PdplSettingsSection(
                apiClient: apiClient,
                onAfterDeletion: () async {
                  if (!mutOn(17405)) { await ref.read(authProvider.notifier).logout(); }
                  if ((mutOn(17406) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(17407)) { context.go(RoutePaths.login); }
                },
              ),
              const SizedBox(height: 16),
              _SettingsTile(
                icon: Icons.logout,
                title: (mutOn(17408) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الخروج' : 'Sign Out',
                iconColor: AppColors.error,
                titleColor: AppColors.error,
                onTap: () => _confirmLogout(context, ref, isArabic),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(17409) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading gym',
          onRetry: () => ref.invalidate(activeGymProvider),
        ),
      )),
    );
  }

  Future<void> _confirmLogout(
    BuildContext context,
    WidgetRef ref,
    bool isArabic,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(17410) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الخروج' : 'Sign Out'),
        content: Text((mutOn(17411) ? (!(isArabic)) : (isArabic))
            ? 'هل تريد تسجيل الخروج من الحساب؟'
            : 'Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(17412) ? (true) : (false))),
            child: Text((mutOn(17413) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(17414) ? (false) : (true))),
            child: Text(
              (mutOn(17415) ? (!(isArabic)) : (isArabic)) ? 'خروج' : 'Sign Out',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if ((mutOn(17416) ? (confirmed != true && !context.mounted) : ((mutOn(17417) ? (confirmed == true) : (confirmed != (mutOn(17418) ? (false) : (true)))) || (mutOn(17419) ? (context.mounted) : (!context.mounted))))) return;

    if (!mutOn(17420)) { await ref.read(authProvider.notifier).logout(); }
    if ((mutOn(17421) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(17422)) { context.go(RoutePaths.login); }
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
          (mutOn(17423) ? (!(isArabic)) : (isArabic)) ? 'هذا الحساب غير مرتبط بصالة' : 'This account is not linked to a gym',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          (mutOn(17424) ? (!(isArabic)) : (isArabic))
              ? 'اطلب من مالك الصالة اضافتك كموظف ثم سجل الدخول مرة أخرى.'
              : 'Ask the gym owner to add you as staff, then sign in again.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }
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
