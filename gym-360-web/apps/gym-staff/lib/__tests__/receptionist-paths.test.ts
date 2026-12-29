import { test, expect } from '@playwright/test';
import { mayOpen, staffNavSections } from '../../components/StaffNav';
import { ptText } from '../pt-text';
import { siteText } from '../site-text';
import { isReceptionistPathAllowed } from '../receptionist-paths';

const menuOf = (subRole: 'owner' | 'manager' | 'receptionist') =>
  staffNavSections({ ...ptText('en'), ...siteText('en') }, subRole, () => true).flatMap((section) => section.items.map((item) => item.href));

test("the desk's menu holds only pages the desk can open, and all of them", () => {
  expect(menuOf('receptionist')).toEqual(['/', '/members', '/trainers', '/packages', '/pt/interests', '/pt/trials', '/pt/finished', '/pt/review', '/billing', '/check-ins']);
});

test('the owner and the manager have every page in their menu', () => {
  for (const role of ['owner', 'manager'] as const) {
    for (const path of ['/staff', '/settings', '/analytics', '/pt/dashboard', '/pt/stories', '/pt/plan-templates', '/billing']) {
      expect(menuOf(role), path).toContain(path);
      expect(mayOpen(role, path)).toBe(true);
    }
  }
});

test('receptionist can open the trainers list to add a coach', () => {
  expect(isReceptionistPathAllowed('/trainers')).toBe(true);
});

test('receptionist cannot open trainer detail pages', () => {
  expect(isReceptionistPathAllowed('/trainers/abc')).toBe(false);
});

test('receptionist keeps the desk pages and stays out of manager pages', () => {
  for (const path of ['/', '/members', '/members/abc', '/check-ins', '/billing', '/pt/trials']) {
    expect(isReceptionistPathAllowed(path), path).toBe(true);
  }
  for (const path of ['/staff', '/settings', '/analytics', '/pt/dashboard', '/trainersX']) {
    expect(isReceptionistPathAllowed(path), path).toBe(false);
  }
});
