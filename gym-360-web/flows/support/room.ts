import { expect } from '@playwright/test';
import { API_URL } from './addresses';

export interface Call {
  key: string;
  query: Record<string, string>;
  body?: unknown;
  gym?: string;
  known: boolean;
}

/** One test's private corner of the pretend API: what it answers, and what the site asked. */
export class Room {
  readonly name = Math.random().toString(36).slice(2, 10);

  /** `answers({ 'GET /gyms': [...] })` — the `data` each address gives back. */
  answers(data: Record<string, unknown>) {
    return this.set(Object.fromEntries(Object.entries(data).map(([key, value]) => [key, { data: value }])));
  }

  /** The address refuses, with the server's reason. */
  refuses(key: string, message: string, status = 400, code = 'REFUSED') {
    return this.set({ [key]: { status, errors: [{ code, message }] } });
  }

  async calls(key?: string): Promise<Call[]> {
    const all = (await (await fetch(`${API_URL}/__test/${this.name}/calls`)).json()) as Call[];
    return key ? all.filter((c) => c.key === key) : all;
  }

  /** Waits until the site has sent `key` and returns the latest one. */
  async sent(key: string): Promise<Call> {
    await expect.poll(async () => (await this.calls(key)).length, { message: `the site sends ${key}` }).toBeGreaterThan(0);
    return (await this.calls(key)).at(-1)!;
  }

  async bodySent(key: string) {
    return (await this.sent(key)).body;
  }

  /** Addresses the page asked for that this test never prepared: the test is not looking at a real page then. */
  async surprises() {
    return [...new Set((await this.calls()).filter((c) => !c.known).map((c) => c.key))];
  }

  close() {
    return fetch(`${API_URL}/__test/${this.name}/calls`, { method: 'DELETE' });
  }

  private async set(replies: Record<string, unknown>) {
    await fetch(`${API_URL}/__test/${this.name}/answers`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(replies) });
  }
}

/** An access token shaped like the server's, good for one hour. */
export const accessToken = (room: string, claims: object = {}) =>
  `h.${Buffer.from(JSON.stringify({ room, exp: Math.floor(Date.now() / 1000) + 3600, ...claims })).toString('base64url')}.s`;
