import { test, expect } from '@playwright/test';
import { drawPage } from '../../../../../../test-support/page';
import { Modal, pressMainButton } from '../modal';
import { SidebarNav } from '../sidebar-nav';

function enterIn(box: { matches: boolean }, buttons: number, key = 'Enter') {
  const pressed: number[] = [];
  const footer = { querySelectorAll: () => Array.from({ length: buttons }, (_, i) => ({ click: () => pressed.push(i) })) };
  const event = { key, nativeEvent: { isComposing: false }, target: { matches: () => box.matches }, preventDefault: () => {} };
  pressMainButton(event as never, footer as never);
  return pressed;
}

test("Enter in a box saves: it presses the window's own button, never Cancel", () => {
  expect(enterIn({ matches: true }, 2)).toEqual([1]);
});

test('Enter does nothing where there is only a way out, in a note of several lines, or with another key', () => {
  expect(enterIn({ matches: true }, 1)).toEqual([]);
  expect(enterIn({ matches: false }, 2)).toEqual([]);
  expect(enterIn({ matches: true }, 2, 'a')).toEqual([]);
});

const MENU = { sections: [{ label: 'x', items: [{ label: 'Members', href: '/members', icon: null }] }], logo: 'Gym', onClose: () => {} };
const asideOf = async (open: boolean) => /<aside class="([^"]*)"/.exec(await drawPage(SidebarNav, { ...MENU, open }))![1].split(' ');

test('on a phone the menu is out of the way until it is asked for; on a computer it stands beside the page', async () => {
  const shut = await asideOf(false);
  expect(shut).toContain('invisible');
  expect(shut).toContain('lg:visible');
  expect(shut).toContain('lg:sticky');
  const out = await asideOf(true);
  expect(out).toContain('visible');
  expect(out).not.toContain('invisible');
});

// WA-10: opened from the end side of a card, a window had all its words pushed to the far side.
test("a window's words start where the page's do, wherever it was opened from", async () => {
  const frame = /role="dialog"[^>]*class="([^"]*)"/.exec(await drawPage(Modal, { open: true, onClose: () => {}, title: 'x', children: null }))![1];
  expect(frame.split(' ')).toEqual(expect.arrayContaining(['text-start', 'whitespace-normal']));
});
