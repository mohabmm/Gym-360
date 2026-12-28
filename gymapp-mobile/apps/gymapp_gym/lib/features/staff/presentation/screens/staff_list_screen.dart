import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/first_login.dart';
import '../../../../core/give_first_password.dart';
import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../../core/staff_passwords.dart';
import '../providers/staff_provider.dart';

class StaffListScreen extends ConsumerWidget {
  const StaffListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff = ref.watch(staffListProvider);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final authState = ref.watch(authProvider).valueOrNull;
    final canAdd = authState?.hasPermission(StaffPermission.addStaff) ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'الموظفون' : 'Staff'),
        actions: [
          IconButton(
            icon: const Icon(Icons.security),
            tooltip: isArabic ? 'صلاحيات' : 'Permissions',
            onPressed: () => context.push(RoutePaths.permissionMatrix),
          ),
        ],
      ),
      floatingActionButton: canAdd
          ? FloatingActionButton(
              onPressed: () => context.push(RoutePaths.addStaff),
              child: const Icon(Icons.person_add),
            )
          : null,
      body: TabletBody(child: staff.when(
        data: (items) {
          if (items.isEmpty) {
            return EmptyState(
              icon: Icons.admin_panel_settings_outlined,
              title: isArabic ? 'لا يوجد موظفون' : 'No staff members',
              subtitle: isArabic ? 'أضف موظفين للجيم' : 'Add staff to your gym',
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(staffListProvider.future),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: items.length,
              itemBuilder: (context, index) {
                return _StaffLine(colleague: items[index]);
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: isArabic ? 'خطأ في التحميل' : 'Error loading staff',
          onRetry: () => ref.invalidate(staffListProvider),
        ),
      )),
    );
  }
}

/// One of the staff: name and job, and for who may, the key to give them a new password.
class _StaffLine extends ConsumerWidget {
  final StaffModel colleague;

  const _StaffLine({required this.colleague});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final auth = ref.watch(authProvider).valueOrNull;
    final mayHelp = mayGiveStaffPassword((userId: auth?.user?.id, role: auth?.staffRole), colleague);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: AvatarWidget(imageUrl: colleague.photoUrl, name: colleague.name, size: 48),
        title: Text(colleague.name, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        subtitle: Text(StaffPermissions.roleDisplayName(colleague.staffRole, isArabic: isArabic)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (mayHelp)
            GiveFirstPasswordButton(
              isIcon: true,
              app: LoginApp.staff,
              person: UserModel(
                id: colleague.userId,
                email: colleague.email ?? '',
                firstName: colleague.name,
                lastName: '',
                phone: colleague.phone,
                role: colleague.staffRole,
              ),
              refresh: (desk) => desk.invalidate(staffListProvider),
            ),
          if (colleague.isActive) _ActivePill(isArabic: isArabic),
        ]),
      ),
    );
  }
}

class _ActivePill extends StatelessWidget {
  final bool isArabic;

  const _ActivePill({required this.isArabic});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: AppColors.success.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
        child: Text(
          isArabic ? 'نشط' : 'Active',
          style: const TextStyle(color: AppColors.success, fontSize: 11, fontWeight: FontWeight.w600),
        ),
      );
}
