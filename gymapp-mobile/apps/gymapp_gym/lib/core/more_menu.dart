import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'permissions.dart';
import 'providers.dart';
import 'router.dart';

/// A page that opens from «المزيد»: who may open it, and the features the gym needs for it.
class _Place {
  final String route;
  final IconData icon;
  final String nameAr;
  final String nameEn;
  final StaffPermission? may;
  final List<String> needs;

  const _Place(this.route, this.icon, this.nameAr, this.nameEn, {this.may, this.needs = const []});

  bool isFor(String role, bool Function(String feature) isOn) =>
      (may == null || StaffPermissions.hasPermission(role, may!)) && needs.every(isOn);
}

const _places = [
  _Place(RoutePaths.exercises, Icons.sports_gymnastics, 'التمارين', 'Exercises', may: StaffPermission.viewExercises, needs: [FeatureFlagKeys.trainingWorkouts]),
  _Place(RoutePaths.revenueDashboard, Icons.monetization_on_outlined, 'لوحة الإيرادات', 'Revenue Dashboard', may: StaffPermission.viewRevenue, needs: [FeatureFlagKeys.gymFinance]),
  _Place(RoutePaths.recordPayment, Icons.attach_money, 'تسجيل دفع', 'Record Payment', may: StaffPermission.recordPayment, needs: [FeatureFlagKeys.gymFinance]),
  _Place(RoutePaths.activePackages, Icons.card_membership_outlined, 'الباقات النشطة', 'Active Packages', may: StaffPermission.viewPayments, needs: [FeatureFlagKeys.ptPackages]),
  _Place(RoutePaths.assignPackage, Icons.assignment_outlined, 'بيع باقة', 'Sell a package', may: StaffPermission.assignPackage, needs: [FeatureFlagKeys.ptPackages]),
  _Place(RoutePaths.packageTemplates, Icons.layers_outlined, 'باقات الحصص', 'Package Templates', may: StaffPermission.managePackageTemplates, needs: [FeatureFlagKeys.ptPackages]),
  _Place(RoutePaths.announcements, Icons.campaign_outlined, 'الإعلانات', 'Announcements', may: StaffPermission.viewAnnouncements, needs: [FeatureFlagKeys.communicationAnnouncements]),
  _Place(RoutePaths.checkInLog, Icons.qr_code_scanner, 'تسجيل الحضور', 'Check-in', may: StaffPermission.viewCheckInLog, needs: [FeatureFlagKeys.gymAttendance]),
  _Place(RoutePaths.coachLeaderboard, Icons.leaderboard_outlined, 'لوحة المدربين', 'Coach Leaderboard', may: StaffPermission.viewLeaderboards, needs: [FeatureFlagKeys.coachLeaderboard]),
  _Place(RoutePaths.memberLeaderboard, Icons.emoji_events_outlined, 'ترتيب الأعضاء', 'Member Leaderboard', may: StaffPermission.viewLeaderboards, needs: [FeatureFlagKeys.gamificationMemberLeaderboard]),
  _Place(RoutePaths.moderateTestimonials, Icons.reviews_outlined, 'مراجعة آراء العملاء', 'Moderate Testimonials', may: StaffPermission.moderateTestimonials, needs: [FeatureFlagKeys.coachTestimonials]),
  _Place(RoutePaths.moderateStories, Icons.auto_awesome_outlined, 'قصص النجاح', 'Success stories', may: StaffPermission.moderateTestimonials, needs: [FeatureFlagKeys.ptSuccessStories]),
  _Place(RoutePaths.ptTrials, Icons.hourglass_bottom, 'أنهوا التجربة ولم يشتركوا', 'Finished trials', needs: [FeatureFlagKeys.ptTrialEndAlerts]),
  _Place(RoutePaths.ptFinished, Icons.autorenew, 'خلصوا ومجددوش', 'Finished, not renewed', needs: [FeatureFlagKeys.ptPackages]),
  _Place(RoutePaths.ptInterests, Icons.thumb_up_alt_outlined, 'مهتمون بالباقات', 'Interested in a package', needs: [FeatureFlagKeys.ptPackageInterest]),
  _Place(RoutePaths.ptChallenge, Icons.emoji_events_outlined, 'مكافآت الشهر الأول', 'First-month rewards', needs: [FeatureFlagKeys.ptTrainingPlan, FeatureFlagKeys.memFirstMonthChallenge]),
  _Place(RoutePaths.ptReview, Icons.fact_check_outlined, 'حصص للمراجعة', 'Sessions to review', needs: [FeatureFlagKeys.ptDualSessionLogging]),
  _Place(RoutePaths.ptDashboard, Icons.insights_outlined, 'لوحة التدريب الشخصي', 'PT dashboard', may: StaffPermission.viewAnalytics, needs: [FeatureFlagKeys.ptOwnerDashboard]),
  _Place(RoutePaths.staff, Icons.admin_panel_settings_outlined, 'الموظفين', 'Staff', may: StaffPermission.viewStaff),
  _Place(RoutePaths.gymProfile, Icons.settings_outlined, 'الإعدادات', 'Settings'),
];

/// The pages of the desk that have no tab of their own.
void showMoreMenu(BuildContext context, WidgetRef ref) {
  final role = ref.read(staffRoleProvider) ?? '';
  final isOn = ref.read(featureFlagsProvider).isEnabled;
  final isArabic = Localizations.localeOf(context).languageCode == 'ar';

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    // A handle to drag, and never under the status bar or the notch.
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final place in _places)
              if (place.isFor(role, isOn))
                ListTile(
                  leading: Icon(place.icon),
                  title: Text(isArabic ? place.nameAr : place.nameEn),
                  onTap: () {
                    Navigator.pop(context);
                    context.push(place.route);
                  },
                ),
          ],
        ),
      ),
    ),
  );
}
