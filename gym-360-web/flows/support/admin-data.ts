export const GOLD = {
  id: 'g1', name: 'Gold House', gymCode: 'GOLD', city: 'Cairo', address: { city: 'Cairo' }, status: 'Active', paymentStatus: 'Overdue', ownerName: 'Samy Adel',
  activeMemberCount: 212, activeTrainerCount: 9, createdAt: '2026-11-01T10:00:00Z',
};
export const SILVER = { ...GOLD, id: 'g2', name: 'Silver House', gymCode: 'SILV', city: 'Giza', address: { city: 'Giza' }, status: 'Suspended', paymentStatus: 'Current', activeMemberCount: 40, createdAt: '2026-12-01T10:00:00Z' };

export const NEW_GYM = {
  id: 'g3', name: 'Bronze House', ownerName: 'Tarek Aly', contact: { email: 'tarek@x.com', phone: '01000000003' }, address: { city: 'Alexandria', state: 'Smouha' },
  requestedPlan: 'Pro', createdAt: '2026-12-20T10:00:00Z',
};

const plan = (id: string, name: string, monthlyPriceEgp: number) => ({
  id, code: id, name, description: '', monthlyPriceEgp, annualPriceEgp: monthlyPriceEgp * 10, memberLimit: 500, trainerLimit: 20, staffLimit: 10, isActive: true, isPublic: true, sortOrder: 1, createdAt: '',
});
export const STARTER = plan('starter', 'Starter', 700);
export const PRO = plan('pro', 'Pro', 1500);
export const FEATURE = { id: 'f1', code: 'data_import', name: 'Data import', category: 'Operations', isActive: true };

export const OWNER = {
  id: 'u1', firstName: 'Samy', lastName: 'Adel', email: 'samy@x.com', role: 'gym_owner', status: 'active', gyms: [{ id: 'g1', name: 'Gold House' }], createdAt: '2026-11-01T10:00:00Z', lastLoginAt: null, isYou: false,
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

export const flagPage = <T>(items: T[]) => ({ items, page: 1, pageSize: 50, totalCount: items.length });

/** What every page of the super admin site reads on a quiet day: two gyms, one waiting, two plans. */
export const quietPlatform = () => ({
  'GET /gyms': { items: [GOLD, SILVER] },
  'GET /gyms/pending': [NEW_GYM],
  'GET /admin/analytics': ANALYTICS,
  'GET /admin/users': [ME, HELPER, OWNER],
  'GET /admin/plans': [STARTER, PRO],
  'GET /admin/features': [FEATURE],
  'GET /admin/plans/feature-matrix': { plans: [STARTER, PRO], features: [FEATURE], matrix: [{ planId: 'starter', featureId: 'f1', isEnabled: false }, { planId: 'pro', featureId: 'f1', isEnabled: true }] },
  'GET /admin/plan-change-log': { items: [] },
  'GET /admin/feature-flags/catalog': [CHAT_FLAG],
  'GET /admin/feature-flags/presets': PRESETS,
  'GET /admin/feature-flags/gyms': flagPage(FLAG_GYMS),
  'GET /admin/feature-flags/audit': flagPage([]),
  'GET /admin/security-settings': { twoFactorRequired: true, ipWhitelistEnabled: false },
  'GET /admin/release-settings': { androidInternalAutoPublish: true, updatedAt: null },
});

/** The page of one gym reads these as well. */
export const goldHousePage = () => ({
  'GET /gyms/g1': GOLD,
  'GET /admin/gyms/g1/subscription': { id: 's1', gymId: 'g1', planId: 'pro', planName: 'Pro' },
  'GET /admin/gyms/g1/feature-overrides': [],
});
