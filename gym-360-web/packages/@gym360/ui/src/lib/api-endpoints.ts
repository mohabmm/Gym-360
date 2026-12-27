// Identity Module
export const IDENTITY = {
  ADMIN_USERS: '/admin/users',
  ADMIN_USER: (id: string) => `/admin/users/${id}`,
  ADMIN_USER_STATUS: (id: string) => `/admin/users/${id}/status`,
  ADMIN_OWNERS: '/admin/owners',
} as const;

// Gyms Module
export const GYMS = {
  LIST: '/gyms',
  DETAIL: (id: string) => `/gyms/${id}`,
  CREATE: '/gyms',
  UPDATE: (id: string) => `/gyms/${id}`,
  // Admin-only lifecycle endpoints are under /admin/gyms/:id
  DELETE: (id: string) => `/admin/gyms/${id}`,
  SUSPEND: (id: string) => `/admin/gyms/${id}/suspend`,
  REACTIVATE: (id: string) => `/admin/gyms/${id}/reactivate`,
  APPROVE: (id: string) => `/admin/gyms/${id}/approve`,
  REJECT: (id: string) => `/admin/gyms/${id}/reject`,
  PENDING: '/gyms/pending',
  MEMBERS: (id: string) => `/gyms/${id}/members`,
  TRAINERS: (id: string) => `/gyms/${id}/trainers`,
  STAFF: (id: string) => `/gyms/${id}/staff`,
  OPERATING_HOURS: (id: string) => `/gyms/${id}/operating-hours`,
  SEASONAL_HOURS: (id: string) => `/gyms/${id}/seasonal-hours`,
  SESSION_POLICY: (id: string) => `/gyms/${id}/session-policy`,
  SECTIONS: (id: string) => `/gyms/${id}/sections`,
  ANALYTICS: (id: string) => `/gyms/${id}/analytics`,
  ADMIN_CREATE_STAFF: (id: string) => `/admin/gyms/${id}/staff/create`,
} as const;

// Training Module
export const TRAINING = {
  EXERCISES: '/training/exercises',
} as const;

// Billing Module
// Admin-only routes (plans, features, matrix, overrides, change log) live under /admin/*.
// Tenant-scoped routes (payments, storage, my-features) stay under /billing/*.
export const BILLING = {
  PAYMENTS: '/billing/payments',
  PLANS: '/admin/plans',
  PLAN: (id: string) => `/admin/plans/${id}`,
  FEATURES: '/admin/features',
  FEATURE: (id: string) => `/admin/features/${id}`,
  PLAN_FEATURES: (planId: string, featureId: string) =>
    `/admin/plans/${planId}/features/${featureId}`,
  PLAN_FEATURE_MATRIX: '/admin/plans/feature-matrix',
  GYM_OVERRIDES: (gymId: string) => `/admin/gyms/${gymId}/feature-overrides`,
  GYM_OVERRIDE: (gymId: string, featureId: string) =>
    `/admin/gyms/${gymId}/feature-overrides/${featureId}`,
  GYM_SUBSCRIPTION: (gymId: string) => `/admin/gyms/${gymId}/subscription`,
  CHANGE_PLAN: (gymId: string) => `/admin/gyms/${gymId}/subscription/plan`,
  PLAN_CHANGE_LOG: '/admin/plan-change-log',
  // The tenant's effective features (plan + per-gym overrides). Gym is supplied
  // via the X-Gym-Id header injected by api-client. The old '/billing/my-features'
  // path 404'd, leaving every FeatureGate stuck on the upgrade prompt.
  MY_FEATURES: '/billing/plan-features',
} as const;

// Admin Module
export const ADMIN = {
  DEPLOY: (scope: string, id?: string) =>
    id ? `/admin/deploy/${scope}/${id}` : `/admin/deploy/${scope}`,
  GYM_PLANS: '/admin/gyms/plans',
  PLATFORM_ANALYTICS: '/admin/analytics',
  CHURN_ANALYTICS: '/admin/analytics/churn',
  PLATFORM_CONFIG: '/admin/platform-config',
  SECURITY_SETTINGS: '/admin/security-settings',
  RELEASE_SETTINGS: '/admin/release-settings',
} as const;

// Feature flags (per-gym presets + overrides). Admin routes require the super_admin role.
export const FEATURE_FLAGS = {
  ME: '/feature-flags/me',
  CATALOG: '/admin/feature-flags/catalog',
  GYMS: '/admin/feature-flags/gyms',
  GYM: (gymId: string) => `/admin/feature-flags/gyms/${gymId}`,
  GYM_PRESET: (gymId: string) => `/admin/feature-flags/gyms/${gymId}/preset`,
  BULK_PRESET: '/admin/feature-flags/gyms/preset',
  GYM_OVERRIDE: (gymId: string, key: string) =>
    `/admin/feature-flags/gyms/${gymId}/overrides/${encodeURIComponent(key)}`,
  PRESETS: '/admin/feature-flags/presets',
  PRESET: (code: string) => `/admin/feature-flags/presets/${encodeURIComponent(code)}`,
  AUDIT: '/admin/feature-flags/audit',
} as const;
