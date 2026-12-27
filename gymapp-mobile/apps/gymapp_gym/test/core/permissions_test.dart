import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/permissions.dart';

const managerOpsPermissions = [
  StaffPermission.viewDashboard,
  StaffPermission.viewAnalytics,
  StaffPermission.addMember,
  StaffPermission.editMember,
  StaffPermission.freezeMember,
  StaffPermission.approveTrainer,
  StaffPermission.addTrainer,
  StaffPermission.createClass,
  StaffPermission.cancelClass,
  StaffPermission.recordPayment,
  StaffPermission.viewRevenue,
  StaffPermission.kioskMode,
  StaffPermission.manualCheckIn,
  StaffPermission.createAnnouncement,
  StaffPermission.moderateTestimonials,
];

const managerAdminPermissions = [
  StaffPermission.managePackageTemplates,
  StaffPermission.addStaff,
  StaffPermission.editStaff,
  StaffPermission.editBranding,
  StaffPermission.editGymProfile,
];

const receptionistFrontDeskPermissions = [
  StaffPermission.viewDashboard,
  StaffPermission.viewMembers,
  StaffPermission.addMember,
  StaffPermission.editMember,
  StaffPermission.freezeMember,
  StaffPermission.addTrainer,
  StaffPermission.viewCheckInLog,
  StaffPermission.manualCheckIn,
  StaffPermission.kioskMode,
  StaffPermission.recordPayment,
  StaffPermission.viewPayments,
  StaffPermission.managePackageTemplates,
  StaffPermission.assignPackage,
  StaffPermission.viewClasses,
  StaffPermission.viewAnnouncements,
];

const receptionistDeniedPermissions = [
  StaffPermission.deleteMember,
  StaffPermission.approveTrainer,
  StaffPermission.createClass,
  StaffPermission.cancelClass,
  StaffPermission.createAnnouncement,
  StaffPermission.viewAnalytics,
  StaffPermission.viewRevenue,
  StaffPermission.viewStaff,
  StaffPermission.addStaff,
  StaffPermission.editGymProfile,
  StaffPermission.editBranding,
  StaffPermission.editSessionPolicies,
  StaffPermission.viewTrainerRatings,
  StaffPermission.moderateTestimonials,
];

void main() {
  /// Asserts [role] has (or, with `granted: false`, lacks) every permission in [permissions].
  void expectPermissions(
    String role,
    Iterable<StaffPermission> permissions, {
    bool granted = true,
  }) {
    for (final permission in permissions) {
      expect(
        StaffPermissions.hasPermission(role, permission),
        granted,
        reason: '$role should ${granted ? '' : 'NOT '}have $permission',
      );
    }
  }

  group('StaffPermissions - owner', () {
    test('has every permission', () {
      expectPermissions(AppConstants.roleOwner, StaffPermission.values);
    });
  });

  group('StaffPermissions - manager', () {
    test('has day-to-day ops permissions', () {
      expectPermissions(AppConstants.roleManager, managerOpsPermissions);
    });

    test('manages packages, staff and branding per the docs matrix', () {
      expectPermissions(AppConstants.roleManager, managerAdminPermissions);
    });

    test('cannot remove members', () {
      expect(
        StaffPermissions.hasPermission(
            AppConstants.roleManager, StaffPermission.deleteMember),
        isFalse,
      );
    });
  });

  group('StaffPermissions - receptionist', () {
    test('has front-desk permissions', () {
      expectPermissions(
          AppConstants.roleReceptionist, receptionistFrontDeskPermissions);
    });

    test('is blocked from management actions', () {
      expectPermissions(
          AppConstants.roleReceptionist, receptionistDeniedPermissions,
          granted: false);
    });
  });

  group('StaffPermissions.roleFromAccessToken', () {
    String token(Map<String, dynamic> claims) {
      String part(Object o) =>
          base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
      return '${part({'alg': 'HS256'})}.${part(claims)}.sig';
    }

    test('reads the per-gym tier from staffSubRole', () {
      expect(
        StaffPermissions.roleFromAccessToken(
            token({'staffRole': 'staff', 'staffSubRole': 'Receptionist'}),
            'staff'),
        AppConstants.roleReceptionist,
      );
      expect(
        StaffPermissions.roleFromAccessToken(
            token({'staffRole': 'staff', 'staffSubRole': 'Manager'}), 'staff'),
        AppConstants.roleManager,
      );
    });

    test('an owner is an owner however the server spells it, from the token or from the login', () {
      for (final (claim, login) in const [('Owner', 'staff'), (null, 'GymOwner'), (null, 'gym_owner'), (null, 'Owner')]) {
        expect(StaffPermissions.roleFromAccessToken(token({if (claim != null) 'staffRole': claim}), login), AppConstants.roleOwner,
            reason: '$claim $login');
      }
    });
    test('owner principals resolve to owner', () {
      expect(
        StaffPermissions.roleFromAccessToken(
            token({'staffRole': 'owner'}), 'owner'),
        AppConstants.roleOwner,
      );
    });

    test('staff without a readable tier get least privilege', () {
      expect(
        StaffPermissions.roleFromAccessToken(
            token({'staffRole': 'staff'}), 'staff'),
        AppConstants.roleReceptionist,
      );
      expect(
        StaffPermissions.roleFromAccessToken('not-a-jwt', 'staff'),
        AppConstants.roleReceptionist,
      );
    });
  });

  group('StaffPermissions - unknown role', () {
    test('returns false for every permission', () {
      for (final p in StaffPermission.values) {
        expect(StaffPermissions.hasPermission('ghost', p), isFalse);
      }
    });

    test('permissionsForRole returns empty set', () {
      expect(StaffPermissions.permissionsForRole('ghost'), isEmpty);
    });
  });

  group('StaffPermissions - case insensitivity', () {
    test('accepts upper-case role names', () {
      expect(
        StaffPermissions.hasPermission('OWNER', StaffPermission.addStaff),
        isTrue,
      );
      expect(
        StaffPermissions.hasPermission('Manager', StaffPermission.recordPayment),
        isTrue,
      );
    });
  });

  group('StaffPermissions.roleDisplayName', () {
    test('localized labels', () {
      expect(
        StaffPermissions.roleDisplayName(AppConstants.roleOwner, isArabic: true),
        'مالك',
      );
      expect(
        StaffPermissions.roleDisplayName(AppConstants.roleOwner, isArabic: false),
        'Owner',
      );
      expect(
        StaffPermissions.roleDisplayName(AppConstants.roleManager, isArabic: false),
        'Manager',
      );
      expect(
        StaffPermissions.roleDisplayName(
            AppConstants.roleReceptionist,
            isArabic: false),
        'Receptionist',
      );
    });

    test('unknown role echoes back input', () {
      expect(StaffPermissions.roleDisplayName('intern'), 'intern');
    });
  });
}
