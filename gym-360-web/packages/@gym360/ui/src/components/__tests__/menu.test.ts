import { test, expect } from '@playwright/test';
import { activeHref, type NavSection } from '../sidebar-nav';

const menu = (...hrefs: string[]): NavSection[] => [{ label: 'Main', items: hrefs.map((href) => ({ label: href, href, icon: null })) }];
const lit = (pathname: string) => activeHref(pathname, [...menu('/', '/gyms', '/gyms/onboarding'), ...menu('/analytics', '/analytics/churn')]);

test('one line of the menu is lit: the page itself, or the list it was opened from', () => {
  expect(lit('/')).toBe('/');
  expect(lit('/gyms/onboarding')).toBe('/gyms/onboarding');
  expect(lit('/gyms/g1')).toBe('/gyms');
  expect(lit('/analytics/churn')).toBe('/analytics/churn');
});

test('a page outside the menu lights nothing', () => {
  expect(lit('/gymsters')).toBeUndefined();
});
