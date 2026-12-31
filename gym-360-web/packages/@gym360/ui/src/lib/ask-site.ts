import { pageLocale } from './locale';
import { fetchWithin, noteNet, type CallOutcome } from './net-page';
import { netText } from './net-text';
import { failureWords } from './server-refusal';

const PATIENCE = 30_000;

/** Sends `body` to one of the site's own addresses; without an answer it throws with why, in the page's language. */
export async function askSite(address: string, body: object): Promise<Response> {
  const how = { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) };
  const answer = await fetchWithin(PATIENCE, address, how).catch(() => null);
  if (answer) return answer;
  const failed: CallOutcome = {};
  await noteNet(failed);
  throw new Error(failed.net === 'online' ? netText.of(pageLocale()).siteAway : failureWords(failed, pageLocale()));
}
