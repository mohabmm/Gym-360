import { test, expect } from '@playwright/test';
import type { MyFeatureFlags } from '../../../types/feature-flags';
import { apiClient } from '../../api-client';
import { FEATURE_DISABLED_EVENT, handleFeatureDisabledError } from '../errors';
import { flagsForPath } from '../route-guard';
import { ApiFeatureFlagService, getFeatureFlagService, setFeatureFlagService, snapshotFromResponse } from '../service';

const answer = (extra: Partial<MyFeatureFlags>): MyFeatureFlags =>
  ({ gymId: 'g1', preset: 'business', flags: {}, enabled: [], refreshAfterSeconds: 60, resolvedAtUtc: '', ...extra });

test('a feature is on when the server lists it or marks it on, never when it is marked off', () => {
  const snapshot = snapshotFromResponse(answer({ enabled: ['classes'], flags: { analytics: true, nutrition: false } }), 'server');
  expect([...snapshot.enabled].sort()).toEqual(['analytics', 'classes']);
  expect(snapshotFromResponse(answer({ enabled: undefined, flags: undefined } as never), 'server').enabled.size).toBe(0);
});

test('flags are asked for again after the time the server says, else every five minutes', () => {
  expect([60, 1, 0, -5].map((refreshAfterSeconds) => snapshotFromResponse(answer({ refreshAfterSeconds }), 'server').refreshAfterSeconds)).toEqual([60, 1, 300, 300]);
});

test('without a browser store the flags still come from the server, and signing out does not fail', async () => {
  apiClient.defaults.adapter = async (config) => ({ data: { data: answer({ enabled: [config.url ?? ''] }) }, status: 200, statusText: '', headers: {}, config });
  const service = new ApiFeatureFlagService();
  expect([...(await service.refresh('g1')).enabled]).toEqual(['/feature-flags/me']);
  expect(service.load('g1').source).toBe('defaults');
  expect(() => service.clear()).not.toThrow();
});

test('in the browser the last flags are kept on the device per gym, and only ours are removed on sign-out', async () => {
  const saved = new Map([['other', '1']]);
  const localStorage = {
    get length() { return saved.size; }, key: (i: number) => [...saved.keys()][i] ?? null, getItem: (k: string) => saved.get(k) ?? null,
    setItem: (k: string, v: string) => void saved.set(k, v), removeItem: (k: string) => void saved.delete(k),
  };
  Object.assign(globalThis, { window: { localStorage } });
  try {
    const service = new ApiFeatureFlagService(async () => answer({ gymId: '', enabled: ['classes'] }));
    await service.refresh('g7');
    expect(service.load('g7')).toMatchObject({ source: 'cache' });
    service.clear();
    expect([...saved.keys()]).toEqual(['other']);
  } finally {
    delete (globalThis as { window?: unknown }).window;
  }
});

test('a page can swap where flags come from', () => {
  const before = getFeatureFlagService();
  const other = new ApiFeatureFlagService();
  setFeatureFlagService(other);
  expect(getFeatureFlagService()).toBe(other);
  setFeatureFlagService(before);
});

test('when a feature was just switched off, the page is told once and the message is friendly', () => {
  const heard: unknown[] = [];
  Object.assign(globalThis, { window: { dispatchEvent: (e: CustomEvent) => heard.push([e.type, e.detail]) } });
  try {
    const off = Object.assign(new Error('raw'), { response: { data: { errors: [{ code: 'FEATURE_DISABLED:classes' }] } } });
    const other = Object.assign(new Error('raw'), { response: { data: { errors: [{ code: 'FORBIDDEN' }] } } });
    handleFeatureDisabledError(off);
    handleFeatureDisabledError(other);
    handleFeatureDisabledError({ response: { data: { errors: [{ code: 'FEATURE_DISABLED:nutrition' }] } } });
    expect(heard).toEqual([[FEATURE_DISABLED_EVENT, { key: 'classes' }], [FEATURE_DISABLED_EVENT, { key: 'nutrition' }]]);
    expect([off.message === 'raw', other.message]).toEqual([false, 'raw']);
  } finally {
    delete (globalThis as { window?: unknown }).window;
  }
});

test('a rule for the home page covers only the home page', () => {
  const rules = [{ prefix: '/', flags: ['home'] }, { prefix: '/pt', flags: ['pt'] }, { prefix: '/pt/trials', flags: ['trials'] }];
  expect(['/', '/members', '/pt', '/pt/x', '/pt/trials/1'].map((p) => flagsForPath(p, rules)?.[0])).toEqual(['home', undefined, 'pt', 'pt', 'trials']);
  expect(flagsForPath('/pt/trials', [...rules].reverse())?.[0]).toBe('trials');
});
