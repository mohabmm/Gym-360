import { FEATURE_FLAG_KEYS } from '../../packages/@gym360/ui/src/lib/feature-flags/keys';

export const GYM_ID = 'gym-1';
export const GYM = `/gyms/${GYM_ID}`;

const hoursAgo = (hours: number) => new Date(Date.now() - hours * 3_600_000).toISOString();

export const flags = (enabled: string[] = Object.values(FEATURE_FLAG_KEYS)) => ({
  'GET /feature-flags/me': { gymId: GYM_ID, preset: 'business', flags: {}, enabled, refreshAfterSeconds: 300, resolvedAtUtc: '' },
});

export const ALI = {
  memberId: 'm1', gymId: GYM_ID, firstName: 'Ali', lastName: 'Hassan', email: 'ali@x.com', phoneNumber: '01001234567', status: 'Active',
  isFrozen: false, section: 'Mens', joinedAt: hoursAgo(24), memberNumber: '101', nationalId: '29001011234567',
};
export const MONA = { ...ALI, memberId: 'm2', firstName: 'Mona', lastName: 'Adel', phoneNumber: '01112223334', section: 'Womens', status: 'Expired' };

export const OMAR = {
  trainerId: 't1', gymId: GYM_ID, firstName: 'Omar', lastName: 'Fathy', email: 'omar@x.com', phoneNumber: '01099999999', status: 'Approved',
  specializations: ['Strength'], bio: 'Ten years', activeMemberCount: 9, rating: 4.5, monthlyScore: 80,
};
export const NEW_COACH = { ...OMAR, trainerId: 't2', firstName: 'Karim', lastName: 'Sami', status: 'Pending' };

const page = <T>(items: T[], extra: object = {}) => ({ items, page: 1, pageSize: 20, totalCount: items.length, totalPages: 1, ...extra });

export const PAYMENT = {
  id: 'pay1', gymId: GYM_ID, memberId: 'm1', memberName: 'Ali Hassan', amount: 3000, currency: 'EGP', paymentMethod: 'Cash', purpose: 'SessionPackage',
  status: 'Completed', receiptNumber: 'R-1', paidAt: hoursAgo(2), createdAt: hoursAgo(2),
};

export const PACKAGE = {
  id: 'pk1', gymId: GYM_ID, trainerId: 't1', memberId: 'm1', templateId: 'tpl1', name: '12 sessions', totalSessions: 12, remainingSessions: 5,
  pricePerSession: 250, totalPrice: 3000, currency: 'EGP', status: 'Active', expiresAt: null, createdAt: hoursAgo(48), memberName: 'Ali Hassan',
};

export const TEMPLATE = { id: 'tpl1', name: '12 sessions', sessionCount: 12, pricePerSession: 250, totalPrice: 3000, validityDays: 60, isActive: true };

/** A working gym: what every page of the staff site reads when nothing special is going on. */
export const quietGym = () => ({
  ...flags(),
  [`GET ${GYM}/members`]: page([ALI, MONA]),
  [`GET ${GYM}/trainers`]: page([OMAR, NEW_COACH]),
  [`GET ${GYM}/classes`]: page([]),
  [`GET ${GYM}/check-ins`]: page([
    { id: 'c1', memberId: 'm1', memberName: 'Ali Hassan', method: 'QR', checkedInAt: hoursAgo(0) },
    { id: 'c2', memberId: 'm2', memberName: 'Mona Adel', method: 'Manual', checkedInAt: hoursAgo(49) },
  ]),
  [`GET ${GYM}/announcements`]: page([]),
  [`GET ${GYM}/staff`]: page([{ id: 's1', userId: 'u1', role: 'Manager', firstName: 'Nada', lastName: 'Ali', email: 'nada@x.com', phoneNumber: '010' }]),
  'GET /billing/revenue': { totalRevenue: 0, currency: 'EGP' },
  'GET /billing/payments': page([PAYMENT]),
  'GET /billing/plans': page([{ id: 'plan1', name: 'Monthly', description: 'Gym only', durationDays: 30, price: 800, isActive: true, memberCount: 40 }]),
  'GET /billing/package-templates': [TEMPLATE],
  'GET /billing/packages': [PACKAGE],
  'GET /billing/plan-features': { gymId: GYM_ID, planCode: 'pro', planName: 'Pro', memberLimit: 500, trainerLimit: 20, staffLimit: -1, features: [{ featureCode: 'data_import', isEnabled: true }] },
  'GET /billing/package-interest': [],
  'GET /billing/trials/not-converted': [],
  'GET /scheduling/sessions/review': [],
  'GET /billing/pt-dashboard': { totals: { trialsFinished: 4, trialsConverted: 3, conversionRate: 75, renewals: 2, newPaidPackages: 3, sessionsLogged: 41 }, coaches: [] },
  'GET /gamification/trainers/leaderboard': page([{ trainerId: 't1', normalizedScore: 91, sessionCount: 30, rating: 4.8, totalRatings: 12 }]),
  'GET /training/reports/plan-summary': { activePlans: 7, workoutsThisMonth: 33, membersTrainingThisMonth: 6, challengeEnabled: false, challengeReached: 0, challengeAwaitingDelivery: 0 },
});
