import { page } from './pages';

const cairo = { street: '9 Nile St', city: 'Cairo', state: 'Maadi', country: 'Egypt', zipCode: '11511', latitude: null, longitude: null };

export const GOLD = {
  id: 'g1', ownerId: 'u1', name: 'Gold House', description: null, gymCode: 'GOLD', address: cairo, contact: { email: 'gold@x.com', phone: '01000000001', website: null },
  status: 'Active', paymentStatus: 'Overdue', amenities: [], branding: null, ownerName: 'Samy Adel', memberCount: 212, trainerCount: 9, createdAt: '2026-11-01T10:00:00Z', updatedAt: '2026-11-01T10:00:00Z',
};
export const SILVER = { ...GOLD, id: 'g2', name: 'Silver House', gymCode: 'SILV', address: { ...cairo, city: 'Giza' }, status: 'Suspended', paymentStatus: 'Paid', memberCount: 40, createdAt: '2026-12-01T10:00:00Z' };

export const NEW_GYM = {
  ...GOLD, id: 'g3', name: 'Bronze House', gymCode: 'BRNZ', ownerName: 'Tarek Aly', contact: { email: 'tarek@x.com', phone: '01000000003', website: null },
  address: { ...cairo, city: 'Alexandria', state: 'Smouha' }, status: 'PendingApproval', paymentStatus: 'Paid', memberCount: 0, trainerCount: 0, createdAt: '2026-12-20T10:00:00Z',
};

const plan = (id: string, name: string, monthlyPriceEgp: number) => ({
  id, code: id, name, description: '', monthlyPriceEgp, annualPriceEgp: monthlyPriceEgp * 10, memberLimit: 500, trainerLimit: 20, staffLimit: 10, isActive: true, isPublic: true, sortOrder: 1, createdAt: '2026-11-01T10:00:00Z', updatedAt: null,
});
export const STARTER = plan('starter', 'Starter', 700);
export const PRO = plan('pro', 'Pro', 1500);
export const FEATURE = { id: 'f1', code: 'data_import', name: 'Data import', category: 'Operations', isActive: true };

export const OWNER = {
  id: 'u1', firstName: 'Samy', lastName: 'Adel', firstNameAr: '', lastNameAr: '', email: 'samy@x.com', phone: null, role: 'gym_owner', adminRole: null, status: 'active', gyms: [{ id: 'g1', name: 'Gold House' }], createdAt: '2026-11-01T10:00:00Z', lastLoginAt: null, isYou: false,
};
export const ME = { ...OWNER, id: 'me', firstName: 'Head', lastName: 'Admin', email: 'head@x.com', role: 'platform_admin', adminRole: 'super_admin', gyms: [], isYou: true };
export const HELPER = { ...ME, id: 'a2', firstName: 'Salma', lastName: 'Nour', email: 'salma@x.com', adminRole: 'support', isYou: false };

export const ANALYTICS = {
  kpis: { totalGyms: 2, totalMembers: 252, totalTrainers: 13, mrr: 2200, mrrChange: 5, activeGymsChange: 0, memberGrowthRate: 3, trainerGrowthRate: 0 },
  revenueTrend: [], gymGrowth: [], memberGrowth: [], cityRevenue: [], planDistribution: [], featureUsage: [{ featureCode: 'data_import', featureName: 'Data import', adoptionRate: 40 }],
  atRiskGyms: [{ id: 'g1', name: 'Gold House', planName: 'Pro', riskScore: 72, riskFactors: ['No visits for 10 days'], lastActivity: '2026-12-10T10:00:00Z', memberCount: 212, monthlyRevenue: 1500 }],
};

export const CHAT_FLAG = { key: 'communication.chat', module: 'communication', kind: 'feature', nameEn: 'Chat', nameAr: 'المحادثات', descriptionEn: 'Messages', descriptionAr: 'رسائل', apps: ['member'] };
export const PRESETS = [
  { code: 'business', nameEn: 'Business', nameAr: 'النادي الكامل', gymCount: 4, values: { 'communication.chat': true } },
  { code: 'pt_module', nameEn: 'PT module', nameAr: 'التدريب الشخصي', gymCount: 1, values: { 'communication.chat': false } },
];
export const FLAG_GYMS = [
  { gymId: 'g1', name: 'Gold House', status: 'Active', presetCode: 'business', overrideCount: 1 },
  { gymId: 'g2', name: 'Silver House', status: 'Suspended', presetCode: 'pt_module', overrideCount: 0 },
];

export const GOLD_FLAGS = {
  gymId: 'g1', name: 'Gold House', presetCode: 'business',
  flags: [{ feature: CHAT_FLAG, enabled: false, source: 'override', hasOverride: true, presetValue: true, reason: null, updatedAtUtc: null }],
};

export const flagPage = <T>(items: T[]) => ({ items, page: 1, pageSize: 50, totalCount: items.length });

/** What every page of the super admin site reads on a quiet day: two gyms, one waiting, two plans. */
export const quietPlatform = () => ({
  'GET /gyms': page([GOLD, SILVER]),
  'GET /gyms/pending': [NEW_GYM],
  'GET /admin/analytics': ANALYTICS,
  'GET /admin/users': [ME, HELPER, OWNER],
  'GET /admin/plans': [STARTER, PRO],
  'GET /admin/features': [FEATURE],
  'GET /admin/plans/feature-matrix': { plans: [STARTER, PRO], features: [FEATURE], matrix: [{ planId: 'starter', featureId: 'f1', isEnabled: false }, { planId: 'pro', featureId: 'f1', isEnabled: true }] },
  'GET /admin/plan-change-log': page([]),
  'GET /admin/feature-flags/catalog': [CHAT_FLAG],
  'GET /admin/feature-flags/presets': PRESETS,
  'GET /admin/feature-flags/gyms': flagPage(FLAG_GYMS),
  'GET /admin/feature-flags/audit': flagPage([]),
  'GET /admin/gyms/plans': [{ gymId: 'g1', planName: 'Pro', monthlyPriceEgp: 1500 }, { gymId: 'g2', planName: 'Starter', monthlyPriceEgp: 700 }],
  'GET /admin/platform-config': { platformName: 'Gym 360', defaultLanguage: 'ar', defaultCurrency: 'EGP', supportEmail: 'help@gym360.com' },
  'GET /admin/security-settings': { twoFactorRequired: true, ipWhitelistEnabled: false, ownFirstPassword: false, canSkipNewPassword: true },
  'GET /admin/release-settings': { androidInternalAutoPublish: true, updatedAt: null },
  'GET /admin/backup-status': { state: 'ok', lastGoodCopyAt: '2026-12-27T01:30:00Z' },
});

/** The page of one gym reads these as well. */
export const goldHousePage = () => ({
  'GET /gyms/g1': GOLD,
  'GET /admin/gyms/g1/subscription': { id: 's1', gymId: 'g1', planId: 'pro', planName: 'Pro' },
  'GET /admin/feature-flags/gyms/g1': GOLD_FLAGS,
  'GET /billing/plan-features': { gymId: 'g1', planCode: 'pro', planName: 'Pro', memberLimit: -1, trainerLimit: 20, staffLimit: 10, features: [] },
});
