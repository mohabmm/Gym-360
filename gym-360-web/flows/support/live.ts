import type { Page, WebSocketRoute } from '@playwright/test';

const END = '\u001e';

interface Said {
  target: string;
  arguments: unknown[];
}

/** The live line (SignalR) between the page and one of the server's hubs, with the server's side in the test's hands. */
export async function liveLine(page: Page, hub: 'config' | 'chat') {
  const said: Said[] = [];
  let line: WebSocketRoute | undefined;
  let token: string | undefined;
  const send = (message: object) => line!.send(JSON.stringify(message) + END);

  await page.route(`**/hubs/${hub}/negotiate**`, (route) => {
    token = route.request().headers().authorization?.replace('Bearer ', '');
    return route.fulfill({
      json: { negotiateVersion: 1, connectionId: 'c1', connectionToken: 't1', availableTransports: [{ transport: 'WebSockets', transferFormats: ['Text'] }] },
      headers: { 'Access-Control-Allow-Origin': route.request().headers().origin ?? '*', 'Access-Control-Allow-Credentials': 'true' },
    });
  });
  await page.routeWebSocket(new RegExp(`/hubs/${hub}\\?`), (socket) => {
    line = socket;
    socket.onMessage((raw) => {
      for (const message of String(raw).split(END).filter(Boolean).map((text) => JSON.parse(text))) {
        if (message.protocol) send({});
        if (message.type !== 1) continue;
        said.push({ target: message.target, arguments: message.arguments });
        if (message.invocationId) send({ type: 3, invocationId: message.invocationId });
      }
    });
  });

  return {
    /** What the page asked the hub for, e.g. `['JoinConversation conv1']`. */
    asked: () => said.map((s) => [s.target, ...s.arguments].join(' ')),
    /** The token the page connected with last. */
    cameWith: () => token,
    /** The server tells the page that something happened. */
    tell: (target: string, news: object = {}) => send({ type: 1, target, arguments: [news] }),
    /** The connection breaks; the page connects again by itself. */
    drop: () => line!.close({ code: 1011, reason: 'gone' }),
  };
}
