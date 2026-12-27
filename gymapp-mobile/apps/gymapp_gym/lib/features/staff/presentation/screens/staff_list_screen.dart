import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/staff_provider.dart';

class StaffListScreen extends ConsumerWidget {
  const StaffListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff = ref.watch(staffListProvider);
    final isArabic = (mutOn(17089) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final authState = ref.watch(authProvider).valueOrNull;
    final canAdd = authState?.hasPermission(StaffPermission.addStaff) ?? (mutOn(17090) ? (true) : (false));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(17091) ? (!(isArabic)) : (isArabic)) ? 'الموظفون' : 'Staff'),
        actions: [
          IconButton(
            icon: const Icon(Icons.security),
            tooltip: (mutOn(17092) ? (!(isArabic)) : (isArabic)) ? 'صلاحيات' : 'Permissions',
            onPressed: () => context.push(RoutePaths.permissionMatrix),
          ),
        ],
      ),
      floatingActionButton: (mutOn(17093) ? (!(canAdd)) : (canAdd))
          ? FloatingActionButton(
              onPressed: () => context.push(RoutePaths.addStaff),
              child: const Icon(Icons.person_add),
            )
          : null,
      body: TabletBody(child: staff.when(
        data: (items) {
          if ((mutOn(17094) ? (!(items.isEmpty)) : mutOn(17095) ? (items.isNotEmpty) : (items.isEmpty))) {
            return EmptyState(
              icon: Icons.admin_panel_settings_outlined,
              title: (mutOn(17096) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد موظفون' : 'No staff members',
              subtitle: (mutOn(17097) ? (!(isArabic)) : (isArabic)) ? 'أضف موظفين للصالة' : 'Add staff to your gym',
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(staffListProvider.future),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final s = items[index];
                return AppCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: AvatarWidget(
                      imageUrl: s.photoUrl,
                      name: s.name,
                      size: 48,
                    ),
                    title: Text(
                      s.name,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    subtitle: Text(
                      _roleLabel(s.staffRole, isArabic),
                    ),
                    trailing: (mutOn(17098) ? (!(s.isActive)) : (s.isActive))
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.success.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              (mutOn(17099) ? (!(isArabic)) : (isArabic)) ? 'نشط' : 'Active',
                              style: const TextStyle(
                                color: AppColors.success,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        : null,
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(17100) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading staff',
          onRetry: () => ref.invalidate(staffListProvider),
        ),
      )),
    );
  }

  String _roleLabel(String role, bool isArabic) {
    switch ((mutOn(17101) ? (role.toUpperCase()) : (role.toLowerCase()))) {
      case AppConstants.roleOwner:
        return (mutOn(17102) ? (!(isArabic)) : (isArabic)) ? 'مالك' : 'Owner';
      case AppConstants.roleManager:
        return (mutOn(17103) ? (!(isArabic)) : (isArabic)) ? 'مدير' : 'Manager';
      case AppConstants.roleReceptionist:
        return (mutOn(17104) ? (!(isArabic)) : (isArabic)) ? 'موظف استقبال' : 'Receptionist';
      default:
        return role;
    }
  }
}
