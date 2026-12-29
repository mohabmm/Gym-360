import { test, expect } from '@playwright/test';
import type { StaffSubRole } from '@gym360/ui';
import CoachPage from '../../app/(dashboard)/trainers/[id]/page';
import TrainersPage from '../../app/(dashboard)/trainers/page';
import StaffPage from '../../app/(dashboard)/staff/page';
import { CoachLeavesWindow } from '../../components/leaving/CoachLeaves';
import apiClient from '../api-client';
import { useCoachLeaves, useStaffLeaves } from '../hooks/useLeaving';
import { everyoneHasACoach, handover, mayLetGo } from '../leaving';
import { leavingWords } from '../leaving-text';
import { drawPage } from '../../../../test-support/page';
import { DESK, GYM, fakeNetwork, runMutation, type SentRequest } from './support';

const JOBS: StaffSubRole[] = ['owner', 'manager', 'receptionist'];
const t = leavingWords.ar;
const as = (staffSubRole: StaffSubRole) => ({ user: { ...DESK, staffSubRole } });
const OMAR = { trainerId: 't1', firstName: 'عمر', lastName: 'عادل', status: 'Approved', specializations: [] };
const NADA = { ...OMAR, trainerId: 't2', firstName: 'ندى' };
const MONA = { memberId: 'm1', firstName: 'منى', lastName: 'علي', sessionsLeft: 4 };

const gym = (clients: object[], coaches: object[]) =>
  fakeNetwork(apiClient, { [`GET /gyms/${GYM}/trainers/t1/work`]: { sessionsThisMonth: 0, sessionsLeft: 4, clients }, [`GET /gyms/${GYM}/trainers`]: { items: coaches } });
const drawWindow = () => drawPage(CoachLeavesWindow, { coach: { id: 't1', name: 'عمر عادل' }, onClose: () => {} });

// D-14, X-14: nobody could be let go from the site.
test('the owner says it of managers and reception, a manager of reception; nobody of the owner or of themselves', () => {
  const lets = (staffSubRole: StaffSubRole) => JOBS.filter((job) => mayLetGo({ userId: 'me', staffSubRole }, { userId: 'u2', staffSubRole: job }));
  expect(lets('owner')).toEqual(['manager', 'receptionist']);
  expect(lets('manager')).toEqual(['receptionist']);
  expect(lets('receptionist')).toEqual([]);
  expect(mayLetGo({ userId: 'me', staffSubRole: 'manager' }, { userId: 'me', staffSubRole: 'manager' })).toBe(false);
});

test('the staff page has the button next to a receptionist', async () => {
  fakeNetwork(apiClient, { [`GET /gyms/${GYM}/staff`]: { items: [{ id: 's1', userId: 'u2', firstName: 'هنا', lastName: 'علي', staffSubRole: 'Receptionist' }] } });
  expect(await drawPage(StaffPage, {}, as('owner'))).toContain(t.left);
});

test("a coach's page has it for the owner and the manager, not for reception", async () => {
  fakeNetwork(apiClient, { [`GET /gyms/${GYM}/trainers/omar`]: { ...OMAR, trainerId: 'omar' } });
  const page = (job: StaffSubRole) => drawPage(CoachPage, {}, { ...as(job), params: { id: 'omar' } });
  expect(await page('manager')).toContain(t.left);
  expect(await page('receptionist')).not.toContain(t.left);
});

test("the window shows the coach's clients with what is left, the other coaches, and that nothing is sold again", async () => {
  gym([MONA], [OMAR, NADA, { ...NADA, trainerId: 't3', firstName: 'كريم', status: 'Pending' }]);
  const html = await drawWindow();
  for (const text of ['منى علي', t.sessionsLeft(4), 'ندى عادل', t.notASale]) expect(html).toContain(text);
  expect(html).not.toContain('كريم');
  expect(html).not.toMatch(/<option value="t1"/);
});

test('with no other coach in the gym, the sessions wait and nobody has to be picked', async () => {
  gym([MONA], [OMAR]);
  const html = await drawWindow();
  expect(html).toContain(t.nobodyElse);
  expect(html).not.toContain('<select');
});

// Only the desk app could hand them over: with the site alone, the sessions waited for ever.
test('clients who were left waiting for a coach are on the trainers page of whoever runs the gym', async () => {
  const list = ({ params }: SentRequest) => ({ items: params?.status === 'left' ? [{ ...OMAR, status: 'Rejected' }, NADA] : [NADA] });
  fakeNetwork(apiClient, { [`GET /gyms/${GYM}/trainers`]: list });
  const page = await drawPage(TrainersPage, {}, as('owner'));
  expect(page).toContain(t.stillWaiting('عمر عادل'));
  expect(page).not.toContain(t.stillWaiting('ندى عادل'));
  expect(await drawPage(TrainersPage, {}, as('receptionist'))).not.toContain(t.stillWaiting('عمر عادل'));
});

test('their window asks only who goes on with them: the coach left before', async () => {
  gym([MONA], [NADA]);
  const html = await drawPage(CoachLeavesWindow, { coach: { id: 't1', name: 'عمر عادل' }, hasLeft: true, onClose: () => {} });
  for (const text of [t.withoutCoach, t.handOver, 'منى علي', t.notASale]) expect(html).toContain(text);
  expect(html).not.toContain(t.whatHappens);
});

test('it is saved once every client has a coach: one for all, or one each', () => {
  const clients = [{ memberId: 'm1', name: 'Mona', sessionsLeft: 4 }, { memberId: 'm2', name: 'Ali', sessionsLeft: 1 }];
  expect(everyoneHasACoach({ everybody: '', own: { m1: 't2' } }, clients)).toBe(false);
  expect(everyoneHasACoach({ everybody: '', own: { m1: 't2', m2: 't3' } }, clients)).toBe(true);
  expect(everyoneHasACoach({ everybody: 't2', own: {} }, clients)).toBe(true);
  expect(everyoneHasACoach({ everybody: '', own: {} }, [])).toBe(true);
  expect(handover({ everybody: 't2', own: { m2: 't3', m1: '' } }, false)).toEqual({ toTrainerId: 't2', clients: [{ memberId: 'm2', trainerId: 't3' }], withoutCoach: false });
  expect(handover({ everybody: '', own: {} }, true)).toEqual({ clients: [], withoutCoach: true });
});

test('both go to the server under this gym, and the lists are read again', async () => {
  const sent = fakeNetwork(apiClient);
  const coach = await runMutation(() => useCoachLeaves('t1'), handover({ everybody: 't2', own: {} }, false));
  const staff = await runMutation(useStaffLeaves, 'u2');
  expect(sent.map((s) => `${s.method} ${s.url}`)).toEqual([`POST /gyms/${GYM}/trainers/t1/leave`, `POST /gyms/${GYM}/staff/u2/leave`]);
  expect(coach.refreshed).toEqual([['coach-work', GYM], ['trainers', GYM], ['trainer-clients', GYM], ['packages', GYM]]);
  expect(staff.refreshed).toEqual([['staff', GYM]]);
});
