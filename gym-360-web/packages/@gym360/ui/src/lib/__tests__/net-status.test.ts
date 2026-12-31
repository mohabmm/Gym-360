import { expect, test } from '@playwright/test';
import { NetMonitor, type NetStatus, type NetWorld } from '../net-status';

/** The computer's network and what is behind it, set by the test. */
class TestNet implements NetWorld {
  network = true;
  internet = true;
  server = true;
  asked = 0;
  private tell: (connected: boolean) => void = () => {};

  constructor(facts: Partial<Pick<TestNet, 'network' | 'internet' | 'server'>> = {}) {
    Object.assign(this, facts);
  }

  hasNetwork = () => this.network;
  /** Questions to the server that get lost on the way, though it works. */
  missesNext = 0;
  serverAnswers = async () => {
    this.asked += 1;
    if (this.missesNext > 0) {
      this.missesNext -= 1;
      return false;
    }
    return this.network && this.internet && this.server;
  };
  internetAnswers = async () => this.network && this.internet;
  onNetworkChange = (tell: (connected: boolean) => void) => {
    this.tell = tell;
    return () => { this.tell = () => {}; };
  };

  drop() {
    this.network = false;
    this.tell(false);
  }

  join() {
    this.network = true;
    this.tell(true);
  }
}

const QUICK = { askAgainAfter: 20, moment: 20 };
const later = (ms = 60) => new Promise((done) => { setTimeout(done, ms); });

async function open(net: TestNet) {
  const monitor = new NetMonitor(net, QUICK);
  const seen: NetStatus[] = [];
  monitor.subscribe(() => seen.push(monitor.now()));
  const stop = monitor.watch();
  await later(5);
  return { monitor, seen, stop };
}

const CASES: [string, TestNet, NetStatus][] = [
  ['everything works', new TestNet(), 'online'],
  ['no network at all', new TestNet({ network: false }), 'noNetwork'],
  ['a Wi-Fi with no internet behind it', new TestNet({ internet: false }), 'noInternet'],
  ['the internet works and Gym 360 does not answer', new TestNet({ server: false }), 'serverDown'],
];
for (const [name, net, status] of CASES) {
  test(`${name}: known as soon as the page is open`, async () => {
    const { monitor, stop } = await open(net);
    expect(monitor.now()).toBe(status);
    stop();
  });
}

test('a call that fails is told why, and many failing together ask once', async () => {
  const net = new TestNet();
  const { monitor, stop } = await open(net);
  net.internet = false;
  net.asked = 0;
  expect(await Promise.all([monitor.callFailed(), monitor.callFailed(), monitor.callFailed()])).toEqual(['noInternet', 'noInternet', 'noInternet']);
  expect(net.asked).toBe(1);
  stop();
});

test('one call that fails while all is well says nothing about the net', async () => {
  const { monitor, seen, stop } = await open(new TestNet());
  expect(await monitor.callFailed()).toBe('online');
  expect(seen).toEqual([]);
  stop();
});

test('a network lost for a moment is not told; one that stays lost is', async () => {
  const net = new TestNet();
  const { monitor, seen, stop } = await open(net);
  net.drop();
  net.join();
  await later();
  expect(seen).toEqual([]);
  net.drop();
  await later();
  expect(monitor.now()).toBe('noNetwork');
  stop();
});

test('back on a network the page knows at once', async () => {
  const net = new TestNet({ network: false });
  const { monitor, stop } = await open(net);
  net.join();
  await later(5);
  expect(monitor.now()).toBe('online');
  stop();
});

test('while something is wrong it keeps asking, and stops once all is well', async () => {
  const net = new TestNet({ server: false });
  const { monitor, stop } = await open(net);
  net.server = true;
  await later();
  expect(monitor.now()).toBe('online');
  net.asked = 0;
  await later(100);
  expect(net.asked).toBe(0);
  stop();
});

test('an answer from the server ends it', async () => {
  const net = new TestNet({ internet: false });
  const { monitor, stop } = await open(net);
  monitor.callAnswered();
  expect(monitor.now()).toBe('online');
  stop();
});

test('behind another tab nothing is asked; coming back asks at once', async () => {
  const net = new TestNet({ network: false });
  const { monitor, stop } = await open(net);
  monitor.pageHidden();
  net.asked = 0;
  await later(100);
  expect(net.asked).toBe(0);
  net.network = true;
  monitor.pageShown();
  await later(5);
  expect(monitor.now()).toBe('online');
  stop();
});

test('a page that is not open yet, or closed, asks nothing', async () => {
  const net = new TestNet({ network: false });
  const monitor = new NetMonitor(net, QUICK);
  expect(await monitor.callFailed()).toBe('online');
  const stop = monitor.watch();
  await later(5);
  stop();
  net.asked = 0;
  await later(100);
  expect(net.asked).toBe(0);
});

test('whoever waits for the net is let through once it is back', async () => {
  const net = new TestNet({ network: false });
  const { monitor, stop } = await open(net);
  let through = false;
  const waiting = monitor.untilOnline().then(() => { through = true; });
  await later(5);
  expect(through).toBe(false);
  net.join();
  await waiting;
  await monitor.untilOnline(); // nothing to wait for
  stop();
});

// On a weak signal one question gets lost now and then: that is not our server being down.
test('the server is called down only when it does not answer twice', async () => {
  const net = new TestNet();
  const monitor = new NetMonitor(net, { askAgainAfter: 1_000, moment: 5 });
  const stop = monitor.watch();
  await monitor.callFailed();
  net.missesNext = 1;
  expect(await monitor.callFailed()).toBe('online');
  net.missesNext = 2;
  expect(await monitor.callFailed()).toBe('serverDown');
  stop();
});

test('the net lost just as the tab is left is told on coming back, and nothing is asked in between', async () => {
  const net = new TestNet();
  const monitor = new NetMonitor(net, { askAgainAfter: 5, moment: 20 });
  const stop = monitor.watch();
  await monitor.callFailed();
  net.drop();
  monitor.pageHidden();
  net.asked = 0;
  await new Promise((done) => { setTimeout(done, 60); });
  expect([net.asked, monitor.now()]).toEqual([0, 'online']);
  monitor.pageShown();
  expect(await monitor.callFailed()).toBe('noNetwork');
  stop();
});
