/** Feature-flag keys shared with the backend (`FeatureKeys` in .NET). Never rename a key. */
export const FEATURE_FLAG_KEYS = {
  // PT module — ON in the pt_module preset.
  PT_TRIAL_SESSIONS: 'pt.trial_sessions',
  PT_PROGRESS_MEASUREMENTS: 'pt.progress_measurements',
  PT_TRIAL_END_ALERTS: 'pt.trial_end_alerts',
  PT_PACKAGES: 'pt.packages',
  PT_DUAL_SESSION_LOGGING: 'pt.dual_session_logging',
  /** The reception may cancel a wrong sale and take a session back; off leaves it to the manager and the owner. */
  PT_DESK_CORRECTIONS: 'pt.desk_corrections',
  PT_RENEWAL_REMINDERS: 'pt.renewal_reminders',
  PT_OWNER_DASHBOARD: 'pt.owner_dashboard',
  PT_TRIAL_RECAP: 'pt.trial_recap',
  PT_PACKAGE_INTEREST: 'pt.package_interest',
  PT_TRIAL_FOLLOWUPS: 'pt.trial_followups',
  PT_EXERCISE_PROGRESS: 'pt.exercise_progress',
  PT_TRAINING_PLAN: 'pt.training_plan',
  PT_PLAN_ASSIGNMENT: 'pt.plan_assignment',
  // Opt-in pilots — OFF in every preset; the Super Admin turns them on per gym.
  MEM_FIRST_MONTH_CHALLENGE: 'mem.first_month_challenge',
  PT_STARTER_PLAN: 'pt.starter_plan',
  PT_PLAN_FOUR_WEEKS: 'pt.plan_four_weeks',
  PT_PLAN_THREE_DAYS: 'pt.plan_three_days',
  PT_PACKAGE_SCAN: 'pt.package_scan',
  PT_STRENGTH_WINS: 'pt.strength_wins',
  PT_GOAL_ROADMAP: 'pt.goal_roadmap',
  PT_SUCCESS_STORIES: 'pt.success_stories',
  PT_VOICE_SESSION_LOG: 'pt.voice_session_log',
  // PT later phase — OFF in pt_module.
  PT_MONTHLY_REPORT: 'pt.monthly_report',
  PT_COACH_RATINGS: 'pt.coach_ratings',
  PT_COACH_PERFORMANCE: 'pt.coach_performance',
  // Settings.
  PT_AUTO_EXPIRY: 'pt.auto_expiry',
  PT_LATE_CANCEL_PAYS_COACH: 'pt.late_cancel_pays_coach',
  // Every other module — OFF in pt_module.
  GYM_MEMBERSHIPS: 'gym.memberships',
  GYM_ATTENDANCE: 'gym.attendance',
  GYM_FINANCE: 'gym.finance',
  PAYMENTS_IN_APP: 'payments.in_app',
  CLASSES: 'classes',
  SCHEDULING_BOOKING: 'scheduling.booking',
  TRAINING_WORKOUTS: 'training.workouts',
  TRAINING_PROGRAMS: 'training.programs',
  TRAINING_REMOTE_WORKOUT: 'training.remote_workout',
  NUTRITION: 'nutrition',
  PROGRESS_PHOTOS: 'progress.photos',
  PROGRESS_INBODY: 'progress.inbody',
  GAMIFICATION_STREAKS: 'gamification.streaks',
  COMMUNICATION_CHAT: 'communication.chat',
  COMMUNICATION_ANNOUNCEMENTS: 'communication.announcements',
  GAMIFICATION_MEMBER_LEADERBOARD: 'gamification.member_leaderboard',
  COACH_LEADERBOARD: 'coach.leaderboard',
  COACH_TESTIMONIALS: 'coach.testimonials',
  ANALYTICS: 'analytics',
  GYM_MEMBER_RECORDS: 'gym.member_records',
  GYM_BRANDING: 'gym.branding',
  GYM_DATA_IMPORT: 'gym.data_import',
  STAFF_CUSTOM_PERMISSIONS: 'staff.custom_permissions',
  INTEGRATIONS_API_ACCESS: 'integrations.api_access',
} as const;

export type FeatureFlagKey = (typeof FEATURE_FLAG_KEYS)[keyof typeof FEATURE_FLAG_KEYS];

const K = FEATURE_FLAG_KEYS;

/**
 * What the app assumes when it has never fetched flags and cannot reach the server:
 * the pt_module preset. Never "all on".
 */
export const PT_MODULE_DEFAULTS: readonly string[] = [
  K.PT_TRIAL_SESSIONS,
  K.PT_PROGRESS_MEASUREMENTS,
  K.PT_TRIAL_END_ALERTS,
  K.PT_PACKAGES,
  K.PT_DUAL_SESSION_LOGGING,
  K.PT_DESK_CORRECTIONS,
  K.PT_RENEWAL_REMINDERS,
  K.PT_OWNER_DASHBOARD,
  K.PT_TRIAL_RECAP,
  K.PT_PACKAGE_INTEREST,
  K.PT_TRIAL_FOLLOWUPS,
  K.PT_EXERCISE_PROGRESS,
  K.PT_TRAINING_PLAN,
  K.PT_PLAN_ASSIGNMENT,
];
