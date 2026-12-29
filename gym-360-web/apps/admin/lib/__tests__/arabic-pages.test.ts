import { join } from 'node:path';
import type { ComponentType } from 'react';
import { test, expect } from '@playwright/test';
import { apiClient } from '@gym360/ui/lib/api-client';
import { GOLD, goldHousePage, quietPlatform } from '../../../../flows/support/admin-data';
import { drawPage, wordsOn, type OnScreen } from '../../../../test-support/page';
import { joinedWords } from '../../../../test-support/joined-words';
import { summarizeGymPlan } from '../gym-detail';
import { ApiFailure, fakeNetwork } from './support';

const HEAD = { id: 'me', name: 'نور سمير', role: 'platform_admin', adminRole: 'super_admin' };

/** Gyms and people with Arabic names: whatever is still in English is the site's own. */
const NAMES: [RegExp, string][] = [
  [/Gold House/g, 'بيت الدهب'], [/Silver House/g, 'بيت الفضة'], [/Bronze House/g, 'بيت البرونز'], [/Samy/g, 'سامي'], [/Adel/g, 'عادل'], [/Tarek Aly/g, 'طارق علي'], [/Head/g, 'نور'], [/"Admin"/g, '"سمير"'], [/Salma/g, 'سلمى'], [/"Nour"/g, '"نور"'],
  [/"Cairo"/g, '"القاهرة"'], [/"Giza"/g, '"الجيزة"'], [/"Alexandria"/g, '"اسكندرية"'], [/"Smouha"/g, '"سموحة"'], [/"Maadi"/g, '"المعادي"'], [/No visits for 10 days/g, 'مفيش زيارات من 10 أيام'],
];
const PAYMENT = { id: 'p1', memberId: 'm1', memberName: 'علي حسن', amount: 900, currency: 'EGP', paymentMethod: 'Cash', purpose: 'SessionPackage', status: 'Completed', receiptNumber: '1007', createdAt: new Date().toISOString() };
const PEOPLE = {
  'GET /gyms/g1/members': [{ memberId: 'm1', firstName: 'علي', lastName: 'حسن', email: 'ali@x.com', status: 'Active', isFrozen: true, joinedAt: '2026-11-01T10:00:00Z' }],
  'GET /gyms/g1/trainers': [{ trainerId: 't1', firstName: 'كريم', lastName: '', status: 'Approved', specializations: ['قوة'], activeMemberCount: 3, rating: 4.5 }],
  'GET /gyms/g1/staff': [{ id: 's1', firstName: 'منى', lastName: 'عادل', role: 'Receptionist', email: 'mona@x.com', phoneNumber: '01000000001' }],
};
const more = { ...PEOPLE, 'GET /billing/payments': [PAYMENT], 'GET /billing/plan-features': { memberLimit: -1, trainerLimit: 5, staffLimit: 3, features: [] } };
const arabicPlatform = () => JSON.parse(NAMES.reduce((text, [from, to]) => text.replace(from, to), JSON.stringify({ ...quietPlatform(), ...goldHousePage(), ...more })));

const refused = () => Object.fromEntries(Object.keys(arabicPlatform()).map((key) => [key, new ApiFailure(500, { errors: [{ code: 'X', message: 'Something went wrong' }] })]));
const SERVERS: Record<string, () => Record<string, unknown>> = { 'with gyms and people': arabicPlatform, 'when the server refuses in English': refused };

/** Read the same in both languages: addresses, codes of gyms, features and sets of features, and the names of the plans. */
const SAME = /Gym 360|https?:\/\/\S+|\S+@\S+|\b(EGP|GOLD|SILV|BRNZ|Starter|Pro|Business|pro|English|AR|EN|business|pt_module|communication\.chat)\b/g;

const gym = { ...GOLD, name: 'بيت الدهب', ownerName: 'سامي', address: { city: 'القاهرة' }, status: 'active', paymentStatus: 'overdue', activeMemberCount: 212, activeTrainerCount: 9 };
const [, PRO] = quietPlatform()['GET /admin/plans'];
const summary = summarizeGymPlan(gym as never, 'Pro', [PRO] as never);
const onScreen = { gymId: 'g1', gym, summary, count: 1 };
const actions = { busyAction: false };
const nothing = () => {};

/** File, the name of its part, what it is given. */
const SEEN: [string, string, object?, OnScreen?][] = [
  ['app/(dashboard)/page.tsx', 'default'],
  ['app/(dashboard)/gyms/page.tsx', 'default'],
  ['app/(dashboard)/gyms/onboarding/page.tsx', 'default'],
  ['app/(dashboard)/gyms/[id]/page.tsx', 'default', {}, { params: { id: 'g1' }, path: '/gyms/g1' }],
  ['app/(dashboard)/users/page.tsx', 'default'],
  ['app/(dashboard)/settings/page.tsx', 'default'],
  ['app/(dashboard)/feature-flags/page.tsx', 'default'],
  ['app/(dashboard)/feature-flags/presets/page.tsx', 'default'],
  ['app/(dashboard)/feature-flags/audit/page.tsx', 'default'],
  ['app/login/page.tsx', 'default'],
  ['app/not-found.tsx', 'default'],
  ['components/gym-detail/gym-people-tabs.tsx', 'GymMembersTab', onScreen],
  ['components/gym-detail/gym-people-tabs.tsx', 'GymTrainersTab', onScreen],
  ['components/gym-detail/gym-people-tabs.tsx', 'GymStaffTab', onScreen],
  ['components/gym-detail/gym-subscription-tab.tsx', 'GymSubscriptionTab', onScreen],
  ['components/gym-revenue-panel.tsx', 'GymRevenuePanel', onScreen],
  ['components/gym-settings-panel.tsx', 'GymSettingsPanel', onScreen],
  ['components/gym-detail/gym-detail-modals.tsx', 'SuspendGymModal', { gym, actions }],
  ['components/gym-detail/gym-detail-modals.tsx', 'ReactivateGymModal', { gym, actions }],
  ['components/gym-detail/gym-detail-modals.tsx', 'DeleteGymModal', { gym, actions }],
  ['components/gym-detail/gym-detail-modals.tsx', 'EditGymModal', { gym, actions }],
  ['components/gym-detail/gym-detail-modals.tsx', 'ChangePlanModal', { actions, plans: [PRO], currentPlanId: '' }],
  ['components/gym-detail/add-staff-modal.tsx', 'AddStaffModal', { gymId: 'g1', gymName: 'بيت الدهب', open: true }],
  ['components/add-gym-modal.tsx', 'AddGymModal', { open: true, owners: [], ownersNotLoaded: false }],
  ['components/onboarding-modals.tsx', 'ApproveGymWindow', { gym: { id: 'g3', name: 'بيت البرونز', ownerName: 'طارق', ownerPhone: '01000000003' } }],
  ['components/onboarding-modals.tsx', 'RejectGymWindow', { gym: { id: 'g3', name: 'بيت البرونز' } }],
  ['components/users/add-gym-owner-modal.tsx', 'AddGymOwnerModal', { open: true }],
  ['components/login-to-pass-on.tsx', 'LoginToPassOn', { title: 'تمت', login: { name: 'علي', email: 'ali@x.com', password: '123' } }],
  ['components/settings/admin-team-tab.tsx', 'AdminTeamTab', { adminUsers: [], actions: { showAddAdmin: true, addAdminForm: { firstName: '', lastName: '', email: '', password: '', adminRole: 'admin' } } }],
  ['components/settings/settings-tabs.tsx', 'SecurityTab', { saved: { ownFirstPassword: true, canSkipNewPassword: false }, isError: false }],
  ['components/settings/settings-tabs.tsx', 'ReleaseAutomationTab', { saved: { androidInternalAutoPublish: true, updatedAt: '2026-12-27T01:30:00Z' }, isError: false }],
];

for (const [file, name, props = {}, screen = {}] of SEEN) {
  // Read while the tests are collected: Playwright understands TypeScript only then.
  // eslint-disable-next-line @typescript-eslint/no-require-imports
  const Part: ComponentType<object> = require(join(__dirname, '../..', file))[name];
  for (const [server, replies] of Object.entries(SERVERS)) test(`in Arabic "${file} ${name}" has no English word on it, ${server}`, async () => {
    fakeNetwork(apiClient, replies());
    const html = await drawPage(Part, { onClose: nothing, onDone: nothing, ...props }, { user: HEAD, ...screen });
    const words = wordsOn(html);
    expect(words.filter((said) => /[A-Za-z]{2,}/.test(said.replace(SAME, ' ')))).toEqual([]);
    expect(joinedWords(html), 'words drawn as one').toEqual([]);
    expect(words.some((said) => /[\u0600-\u06FF]/.test(said)), 'there are words').toBe(true);
  });
}
