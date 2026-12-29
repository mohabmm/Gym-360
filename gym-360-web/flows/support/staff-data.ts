import { FEATURE_FLAG_KEYS } from '../../packages/@gym360/ui/src/lib/feature-flags/keys';
import { page } from './pages';

export const GYM_ID = 'gym-1';
export const GYM = `/gyms/${GYM_ID}`;

const hoursAgo = (hours: number) => new Date(Date.now() - hours * 3_600_000).toISOString();

export const flags = (enabled: string[] = Object.values(FEATURE_FLAG_KEYS)) => ({
  'GET /feature-flags/me': { gymId: GYM_ID, preset: 'business', flags: {}, enabled, refreshAfterSeconds: 300, resolvedAtUtc: '' },
});

export const ALI = {
  memberId: 'm1', gymId: GYM_ID, firstName: 'Ali', lastName: 'Hassan', email: 'ali@x.com', phoneNumber: '01001234567', profilePhotoUrl: null, role: 'trainee', status: 'active',
  isFrozen: false, section: 'Mens', joinedAt: hoursAgo(24), memberNumber: '101', nationalId: '29001011234567',
};
/** Her membership is frozen. (The server has no "expired" members.) */
export const MONA = { ...ALI, memberId: 'm2', firstName: 'Mona', lastName: 'Adel', phoneNumber: '01112223334', section: 'Womens', memberNumber: '102', isFrozen: true };

export const OMAR = {
  trainerId: 't1', gymId: GYM_ID, firstName: 'Omar', lastName: 'Fathy', email: 'omar@x.com', phoneNumber: '01099999999', profilePhotoUrl: null, status: 'Approved',
  specializations: ['Strength'], bio: 'Ten years', activeMemberCount: 9, rating: 4.5, monthlyScore: 80,
};
export const NEW_COACH = { ...OMAR, trainerId: 't2', firstName: 'Karim', lastName: 'Sami', status: 'Pending' };

export const visit = (id: string, member: typeof ALI, method: string, checkedInAt = hoursAgo(0)) => ({
  id, gymId: GYM_ID, memberId: member.memberId, method, checkedInAt, staffId: null, memberName: `${member.firstName} ${member.lastName}`, memberPhotoUrl: null, memberNumber: null,
});

const MANAGER = { id: 's1', gymId: GYM_ID, userId: 'u1', role: 'Manager', firstName: 'Nada', lastName: 'Ali', email: 'nada@x.com', phoneNumber: '010', profilePhotoUrl: null };

export const PAYMENT = {
  id: 'pay1', gymId: GYM_ID, memberId: 'm1', memberName: 'Ali Hassan', amount: 3000, currency: 'EGP', paymentMethod: 'Cash', purpose: 'SessionPackage', referenceId: 'pk1',
  status: 'Completed', receiptNumber: 'R-1', recordedBy: 'desk-1', voidReason: null, paidAt: hoursAgo(2), createdAt: hoursAgo(2),
};

export const PACKAGE = {
  id: 'pk1', gymId: GYM_ID, trainerId: 't1', trainerName: 'Omar Fathy', memberId: 'm1', templateId: 'tpl1', name: '12 sessions', totalSessions: 12, remainingSessions: 5,
  pricePerSession: 250, totalPrice: 3000, currency: 'EGP', status: 'Active', expiresAt: null, usageHistory: [], assignedBy: 'desk-1', createdAt: hoursAgo(48), isTrial: false, memberName: 'Ali Hassan', paidAmount: 2000, moneyState: 'PartPaid', coachLeft: false, memberLeft: false, finishedAt: null,
  cancelledSessions: 0, cancelledAt: null, cancelledByName: null, cancelReason: null, givenBackAmount: 0, amountDue: 3000, takenValue: 1750, forgivenAmount: 0,
  priceBefore: null, priceCorrectedByName: null, priceCorrectionReason: null, priceCorrectedAt: null,
};

export const TEMPLATE = {
  id: 'tpl1', gymId: GYM_ID, name: '12 sessions', sessionCount: 12, pricePerSession: 250, totalPrice: 3000, currency: 'EGP', isActive: true, createdAt: hoursAgo(48), validityDays: 60,
};

const MONTHLY = { id: 'plan1', gymId: GYM_ID, name: 'Monthly', durationDays: 30, price: 800, currency: 'EGP', features: [], isActive: true, sortOrder: 1, createdAt: hoursAgo(48) };

/** A working gym: what every page of the staff site reads when nothing special is going on. */
export const quietGym = () => ({
  ...flags(),
  [`GET ${GYM}`]: { id: GYM_ID, name: 'First Gym', status: 'Active', contact: { phone: '01012345678', email: 'gym@x.com' }, address: null, amenities: ['Parking'], branding: null },
  [`GET ${GYM}/members`]: page([ALI, MONA]),
  [`GET ${GYM}/trainers`]: [OMAR, NEW_COACH],
  [`GET ${GYM}/classes`]: [],
  [`GET ${GYM}/check-ins`]: page([
    visit('c1', ALI, 'QR'),
    visit('c2', MONA, 'Manual', hoursAgo(49)),
  ]),
  [`GET ${GYM}/announcements`]: page([]),
  [`GET ${GYM}/staff`]: [MANAGER],
  [`GET ${GYM}/operating-hours`]: [],
  'GET /billing/revenue': { totalRevenue: 0, currency: 'EGP' },
  'GET /billing/payments': page([PAYMENT]),
  'GET /billing/plans': [MONTHLY],
  'GET /billing/package-templates': [TEMPLATE],
  'GET /billing/packages': [PACKAGE],
  'GET /billing/packages/finished': [],
  'GET /billing/packages/pk1/payments': [],
  'GET /billing/plan-features': { gymId: GYM_ID, planCode: 'pro', planName: 'Pro', memberLimit: 500, trainerLimit: 20, staffLimit: -1, features: [{ featureCode: 'data_import', isEnabled: true }] },
  'GET /billing/package-interest': [],
  'GET /billing/trials/not-converted': [],
  'GET /scheduling/sessions/review': [],
  'GET /progress/stories/pending': [],
  'GET /progress/stories': [],
  'GET /billing/pt-dashboard': { totals: { trialsFinished: 4, trialsConverted: 3, conversionRate: 75, renewals: 2, newPaidPackages: 3, sessionsLogged: 41, moneyReceived: 3400, moneyGivenBack: 500 }, coaches: [] },
  'GET /gamification/trainers/leaderboard': [{ trainerId: 't1', normalizedScore: 91, totalRatings: 12, uniqueClients: 9, sessionCount: 30, isCoachOfTheMonth: true, averageRating: 4.6 }],
  'GET /training/reports/plan-summary': { activePlans: 7, workoutsThisMonth: 33, membersTrainingThisMonth: 6, challengeEnabled: false, challengeReached: 0, challengeAwaitingDelivery: 0 },
});
