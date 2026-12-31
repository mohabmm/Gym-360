type Fetch = typeof fetch;

/** How Next asks for the next page of the site. */
const asksForPage = (init?: RequestInit) => new Headers(init?.headers).get('RSC') === '1';

/** The proxy answers these in place of a site that is being started again; "not found" in the site's own words is an answer. */
const isAway = ({ status, headers }: Response) =>
  (status >= 502 && status <= 504) || (status === 404 && (headers.get('Content-Type') ?? '').startsWith('text/plain'));

/**
 * Next leaves the site for the browser's own "no internet" page when the next page cannot be fetched, and everything
 * on screen is gone. Here the question for a page waits until the net is back instead: the person stays where they
 * are, with the line on top saying why, and the page they pressed opens by itself.
 */
export function pagesWaitForNet(real: Fetch, untilWorthTrying: () => Promise<void>): Fetch {
  return async (input, init) => {
    if (!asksForPage(init)) return real(input, init);
    for (;;) {
      const answer = await real(input, init).catch(() => null);
      if (answer && !isAway(answer)) return answer;
      init?.signal?.throwIfAborted();
      await untilWorthTrying();
    }
  };
}
