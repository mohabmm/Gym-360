import { defineConfig, devices } from '@playwright/test';
import { ADMIN_URL, API_PORT, AUTH_SECRET, STAFF_URL } from './flows/support/addresses';

/**
 * The two real sites, built and started, in front of a small pretend API (flows/stub/server.mjs).
 * Needs Google Chrome: `npm run test:flows`. No staging, no real account, no real data.
 */
const site = (app: 'admin' | 'gym-staff', url: string) => ({
  command: `npx next build && npx next start -p ${new URL(url).port}`,
  cwd: `apps/${app}`,
  url: `${url}/login`,
  timeout: 420_000,
  reuseExistingServer: !process.env.CI,
  env: { NEXT_PUBLIC_API_URL: `http://localhost:${API_PORT}/api/v1`, NEXTAUTH_URL: url, NEXTAUTH_SECRET: AUTH_SECRET, NEXT_TELEMETRY_DISABLED: '1' },
});

export default defineConfig({
  testDir: './flows',
  testMatch: /\.flow\.ts$/,
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: 0,
  workers: process.env.CI ? 3 : 2,
  timeout: 45_000,
  expect: { timeout: 10_000 },
  reporter: [['list']],
  use: { ...devices['Desktop Chrome'], channel: 'chrome', timezoneId: 'Africa/Cairo', actionTimeout: 10_000, screenshot: 'only-on-failure' },
  projects: [
    { name: 'staff', testDir: './flows/staff', use: { baseURL: STAFF_URL } },
    { name: 'super-admin', testDir: './flows/admin', use: { baseURL: ADMIN_URL } },
  ],
  webServer: [
    { command: `node flows/stub/server.mjs ${API_PORT}`, url: `http://localhost:${API_PORT}/health`, reuseExistingServer: !process.env.CI },
    site('gym-staff', STAFF_URL),
    site('admin', ADMIN_URL),
  ],
});
