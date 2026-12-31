/**
 * What stands between the page and Gym 360, if anything. "No internet" and "our server is down" are kept apart:
 * telling somebody to check a net that works sends them looking for a fault that is not theirs. The phone apps
 * tell the same four apart (gymapp_core, net_status.dart).
 */
export type NetStatus = 'online' | 'noNetwork' | 'noInternet' | 'serverDown';

/** Everything outside the page that is asked. None of the questions throws, and each gives up in seconds. */
export interface NetWorld {
  hasNetwork: () => boolean;
  serverAnswers: () => Promise<boolean>;
  internetAnswers: () => Promise<boolean>;
  onNetworkChange: (tell: (connected: boolean) => void) => () => void;
}

interface Waits {
  askAgainAfter: number;
  /** Going from one network to another loses it for a moment. */
  moment: number;
}

/**
 * Knows whether Gym 360 can be reached, and if not, why. The world is asked when the browser says that the network
 * changed and when a call fails, and every few seconds while something is wrong; otherwise nothing is asked.
 */
export class NetMonitor {
  private status: NetStatus = 'online';
  private readonly listeners = new Set<() => void>();
  private asking: Promise<NetStatus> | null = null;
  private next: ReturnType<typeof setTimeout> | undefined;
  private answers = 0;
  private watching = false;
  private hidden = false;

  constructor(private readonly world: NetWorld, private readonly waits: Waits = { askAgainAfter: 5_000, moment: 2_000 }) {}

  now = () => this.status;

  subscribe = (listener: () => void) => {
    this.listeners.add(listener);
    return () => { this.listeners.delete(listener); };
  };

  /** From when the page is on screen until the returned function is called. */
  watch() {
    this.watching = true;
    const stopListening = this.world.onNetworkChange((connected) => {
      if (connected) void this.ask();
      else this.askIn(this.waits.moment);
    });
    void this.ask();
    return () => {
      this.watching = false;
      stopListening();
      clearTimeout(this.next);
    };
  }

  /** Any answer from Gym 360 itself, a refusal too. */
  callAnswered() {
    this.answers += 1;
    this.becomes('online');
  }

  /** A call got no answer: what is in the way ('online' when nothing is, and it was only that call). */
  async callFailed(): Promise<NetStatus> {
    return this.watching && this.status === 'online' ? this.ask() : this.status;
  }

  pageHidden() {
    this.hidden = true;
    clearTimeout(this.next);
  }

  pageShown() {
    this.hidden = false;
    if (this.status !== 'online' || !this.world.hasNetwork()) void this.ask();
  }

  untilOnline(): Promise<void> {
    if (this.status === 'online') return Promise.resolve();
    return new Promise((through) => {
      const stop = this.subscribe(() => {
        if (this.status !== 'online') return;
        stop();
        through();
      });
    });
  }

  private ask() {
    this.asking ??= this.askTheWorld().finally(() => { this.asking = null; });
    return this.asking;
  }

  private async askTheWorld() {
    clearTimeout(this.next);
    const answersBefore = this.answers;
    const found = await this.whatIsWrong();
    // The server answered something else meanwhile: that is newer than this.
    if (this.answers === answersBefore) this.becomes(found);
    return this.status;
  }

  private async whatIsWrong(): Promise<NetStatus> {
    const internet = this.world.internetAnswers();
    if (await this.world.serverAnswers()) return 'online';
    if (!this.world.hasNetwork()) return 'noNetwork';
    if (!(await internet)) return 'noInternet';
    // On a weak signal one question gets lost now and then.
    return (await this.world.serverAnswers()) ? 'online' : 'serverDown';
  }

  private becomes(status: NetStatus) {
    const changed = status !== this.status;
    this.status = status;
    clearTimeout(this.next);
    if (status !== 'online') this.askIn(this.waits.askAgainAfter);
    if (changed) this.listeners.forEach((tell) => tell());
  }

  private askIn(wait: number) {
    clearTimeout(this.next);
    if (this.watching && !this.hidden) this.next = setTimeout(() => void this.ask(), wait);
  }
}
