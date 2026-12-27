import { test, expect } from '@playwright/test';
import type { QueryClient } from '@tanstack/react-query';
import apiClient from '../api-client';
import { useDataImportJob, useDataImportJobs, useStartDataImport } from '../hooks/useDataImport';
import { usePlanSettings, useSavePlanSettings } from '../hooks/usePlanSettings';
import {
  useArchivePlanTemplate, useDuplicatePlanTemplate, useExerciseSearch, usePlanTemplate, usePlanTemplates, useSavePlanTemplate,
} from '../hooks/usePlanTemplates';
import { GYM, fakeNetwork, renderHook, runMutation, runQuery } from './support';

const URL = '/training/plan-templates';

test('a new template belongs to the gym; saving an existing one changes only that one', async () => {
  const sent = fakeNetwork(apiClient, { [`POST ${URL}`]: { id: 'n' }, [`PUT ${URL}/p1`]: { id: 'p1' } });
  const content = { name: 'P' };
  expect((await runMutation(useSavePlanTemplate, { id: null, content })).data).toEqual({ id: 'n' });
  expect((await runMutation(useSavePlanTemplate, { id: 'p1', content })).refreshed).toEqual([['plan-templates']]);
  expect(sent).toEqual([
    { method: 'POST', url: URL, body: { asGymTemplate: true, content } },
    { method: 'PUT', url: `${URL}/p1`, body: content },
  ]);
});

test('copying and archiving a template', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(useDuplicatePlanTemplate, { id: 'p1', name: 'P (copy)' });
  await runMutation(useArchivePlanTemplate, 'p1');
  expect(sent).toEqual([
    { method: 'POST', url: `${URL}/p1/duplicate`, body: { asGymTemplate: true, name: 'P (copy)' } },
    { method: 'DELETE', url: `${URL}/p1` },
  ]);
});

test('templates and one template are read; "new" reads nothing', async () => {
  fakeNetwork(apiClient, { [`GET ${URL}`]: [{ id: 'p1' }], [`GET ${URL}/p1`]: { summary: { id: 'p1' } }, [`GET ${URL}/null`]: {} });
  expect((await runQuery(usePlanTemplates)).data).toEqual([{ id: 'p1' }]);
  const one = await runQuery(() => usePlanTemplate('p1'));
  expect([one.data, one.enabled]).toEqual([{ summary: { id: 'p1' } }, true]);
  expect((await runQuery(() => usePlanTemplate(null))).enabled).toBe(false);
});

test('the exercise library is searched from two letters on', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /training/plan-exercises': { items: [{ id: 'e1' }] } });
  expect((await runQuery(() => useExerciseSearch(' b '))).enabled).toBe(false);
  const found = await runQuery(() => useExerciseSearch(' be '));
  expect([found.data, found.enabled]).toEqual([[{ id: 'e1' }], true]);
  expect(sent.at(-1)?.params).toEqual({ search: 'be', pageSize: 10 });
});

test('plan settings are read and only the changed part is saved', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /training/plan-settings': { inactiveDays: 5 }, 'PUT /training/plan-settings': { inactiveDays: 7 } });
  expect((await runQuery(usePlanSettings)).data).toEqual({ inactiveDays: 5 });
  const { data, refreshed } = await runMutation(useSavePlanSettings, { inactiveDays: 7 });
  expect(sent[1].body).toEqual({ inactiveDays: 7 });
  expect([data, refreshed]).toEqual([{ inactiveDays: 7 }, [['plan-settings']]]);
});

const JOBS = `/gyms/${GYM}/imports`;

test('uploading a member file sends the file and where it came from', async () => {
  let form: FormData | undefined;
  apiClient.defaults.adapter = async (config) => {
    form = config.data as FormData;
    return { data: { data: 'job-1' }, status: 200, statusText: '', headers: {}, config };
  };
  const file = new File(['x'], 'members.xlsx');
  const { data, refreshed } = await runMutation(() => useStartDataImport(GYM), { file, source: 'Odoo' });
  expect([data, refreshed]).toEqual(['job-1', [['data-imports', GYM]]]);
  expect(form?.get('source')).toBe('Odoo');
  expect((form?.get('file') as File).name).toBe('members.xlsx');
  await expect(runMutation(() => useStartDataImport(undefined), { file, source: 'Excel' })).rejects.toThrow('gymId is required');
});

const refetchEvery = (client: QueryClient) => {
  const [query] = client.getQueryCache().getAll();
  return (query.options as unknown as { refetchInterval: (q: unknown) => number | false }).refetchInterval(query);
};

test('a running import is checked again by itself, and a finished one is left alone', async () => {
  for (const [status, list, one] of [['Pending', 3000, 2000], ['Processing', 3000, 2000], ['Completed', false, false], ['Failed', false, false]] as const) {
    fakeNetwork(apiClient, { [`GET ${JOBS}`]: [{ status: 'Completed' }, { status }], [`GET ${JOBS}/j1`]: { status } });
    const jobs = renderHook(() => useDataImportJobs(GYM)).client;
    const job = renderHook(() => useDataImportJob(GYM, 'j1')).client;
    await Promise.all([jobs, job].map((c) => c.getQueryCache().getAll()[0].fetch()));
    expect([refetchEvery(jobs), refetchEvery(job)]).toEqual([list, one]);
  }
});

test('imports wait for a gym and a job', async () => {
  fakeNetwork(apiClient, { [`GET ${JOBS}`]: undefined, 'GET /gyms/undefined/imports': undefined, [`GET ${JOBS}/undefined`]: {} });
  expect((await runQuery(() => useDataImportJobs(GYM))).data).toEqual([]);
  expect((await runQuery(() => useDataImportJobs(undefined))).enabled).toBe(false);
  expect((await runQuery(() => useDataImportJob(GYM, undefined))).enabled).toBe(false);
});
