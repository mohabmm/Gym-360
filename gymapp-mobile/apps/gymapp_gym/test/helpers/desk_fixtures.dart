import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';

import 'phone.dart';

/// A member whose every text is as long as a real one gets.
const longMember = UserModel(
  id: 'member-long',
  email: 'abdelrahman.abdelaziz.elmansoury@first-gym-newcairo.com',
  firstName: 'عبدالرحمن عبدالعزيز',
  lastName: 'المنصوري الشرقاوي',
  phone: '+201001234567',
  memberNumber: '100245',
  nationalId: '29801011234567',
  role: 'trainee',
  status: 'active',
  gymMemberships: [GymMembershipModel(gymId: 'gym-1', membershipType: 'Personal Training Premium Annual', status: 'Active')],
);

const shortMember = UserModel(
  id: 'member-short',
  email: 'mona@gym.eg',
  firstName: 'منى',
  lastName: 'علي',
  phone: '01001234567',
  memberNumber: '12',
  role: 'trainee',
  status: 'active',
);

const longCoach = UserModel(
  id: 'coach-long',
  email: 'coach@gym.eg',
  firstName: 'Abdelrahman Abdelaziz',
  lastName: 'Elmansoury Elsharkawy',
  phone: '+201112223334',
  role: 'trainer',
  status: 'active',
);

/// A running package with the long coach: [left] of [total] sessions.
SessionPackageModel runningPackage({int total = 12, int left = 3, String id = 'pkg-1'}) => SessionPackageModel(
      id: id,
      memberId: longMember.id,
      memberName: longArabicName,
      trainerId: longCoach.id,
      trainerName: longEnglishName,
      packageName: 'باقة التدريب الشخصي الذهبية ٣٦ حصة',
      totalSessions: total,
      remainingSessions: left,
    );

const templates = [
  SessionPackageTemplateModel(id: 'tpl-10', gymId: 'gym-1', name: '10 sessions', nameAr: '١٠ حصص', sessionCount: 10, totalPrice: 1500, currency: 'EGP'),
  SessionPackageTemplateModel(
    id: 'tpl-30',
    gymId: 'gym-1',
    name: 'Gold personal training package',
    nameAr: 'باقة التدريب الشخصي الذهبية مع متابعة التغذية',
    sessionCount: 30,
    totalPrice: 3650,
    currency: 'EGP',
  ),
];

PtDashboard deskNumbers() => PtDashboard.fromJson(const {
      'totals': {'conversionRate': 66.6, 'renewals': 12, 'newPaidPackages': 14, 'sessionsLogged': 1234, 'activeTrials': 3, 'trialsFinished': 9, 'trialsConverted': 6},
      'coaches': [
        {'trainerId': 'coach-long', 'trainerName': longEnglishName, 'trialsFinished': 9, 'trialsConverted': 6, 'conversionRate': 66.6, 'renewals': 12, 'newPaidPackages': 14, 'sessionsLogged': 1234},
        {'trainerId': 'coach-quiet', 'trainerName': longArabicName, 'trialsFinished': 0, 'trialsConverted': 0, 'conversionRate': 0, 'renewals': 0, 'newPaidPackages': 0, 'sessionsLogged': 7},
      ],
    });

PackageInterestLead lead({String id = 'lead-1', int? requested = 30, String source = 'Renewal'}) => PackageInterestLead(
      id: id,
      memberId: longMember.id,
      memberName: longArabicName,
      memberPhone: '+201001234567',
      trainerId: longCoach.id,
      trainerName: longEnglishName,
      source: source,
      requestedSessions: requested,
      recommendedSessions: 12,
      requestedPackageName: requested == null ? null : 'باقة التدريب الشخصي الذهبية',
      state: 'pending',
      createdAt: DateTime(2026, 12, 2, 18, 30),
    );

NotConvertedTrial finishedTrial({int daysAgo = 16}) => NotConvertedTrial(
      packageId: 'pkg-trial',
      memberId: longMember.id,
      memberName: longArabicName,
      trainerName: longEnglishName,
      finishedAt: DateTime(2026, 12, 6),
      daysSinceFinished: daysAgo,
      windowClosed: daysAgo > 14,
    );

SessionModel disputedSession({String? reason}) => SessionModel(
      id: 'session-1',
      gymId: 'gym-1',
      trainerId: longCoach.id,
      memberId: longMember.id,
      scheduledAt: DateTime(2026, 12, 20, 19),
      durationMinutes: 60,
      sessionType: 'PersonalTraining',
      focus: 'تمرين الجزء العلوي: صدر وكتف وتراي مع تمارين الإطالة',
      status: 'Completed',
      createdAt: DateTime(2026, 12, 20, 20),
      memberConfirmation: 'Disputed',
      disputeReason: reason,
    );
