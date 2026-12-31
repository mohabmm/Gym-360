import type { AxiosInstance, InternalAxiosRequestConfig } from 'axios';
import { noteNet, pageNet } from './net-page';
import type { NetMonitor } from './net-status';

const PATIENCE = 3_000;

/** The person's own net is what is missing. */
const isCutOff = (net: Pick<NetMonitor, 'now'>) => ['noNetwork', 'noInternet'].includes(net.now());

/** A call that did not leave, for there is no way through. */
class NotSent extends Error {
  readonly code = 'ERR_NETWORK';
}

const waits = new WeakMap<InternalAxiosRequestConfig, () => void>();

const carriesFile = ({ data }: InternalAxiosRequestConfig) => typeof FormData !== 'undefined' && data instanceof FormData;

/** Asks about the net when the call goes without an answer for a while, and gives it up when there is none. */
function giveUpWithoutNet(config: InternalAxiosRequestConfig, net: Pick<NetMonitor, 'now' | 'callFailed'>, patience: number) {
  // A sheet or a photo fills a weak line by itself, and the question about the net would get lost.
  if (config.signal || carriesFile(config)) return;
  const givesUp = new AbortController();
  config.signal = givesUp.signal;
  const ask = async () => {
    await net.callFailed();
    if (waits.has(config) && isCutOff(net)) givesUp.abort();
  };
  const wait = setTimeout(() => void ask(), patience);
  waits.set(config, () => clearTimeout(wait));
}

function isOver(config?: InternalAxiosRequestConfig) {
  if (!config) return;
  waits.get(config)?.();
  waits.delete(config);
}

/**
 * Nobody waits for a call that has no way through: with no internet it is not sent, and one that hangs (a gym's Wi-Fi
 * whose line is down takes it and never answers) ends once that is known. Every answer and every failure is told to
 * the watch over the net, and `error.net` says what was in the way.
 */
export function watchCalls(client: AxiosInstance, net: Pick<NetMonitor, 'now' | 'callFailed' | 'callAnswered'> = pageNet, patience = PATIENCE) {
  client.interceptors.request.use((config) => {
    if (isCutOff(net)) throw new NotSent('no internet');
    giveUpWithoutNet(config, net, patience);
    return config;
  });
  client.interceptors.response.use(
    (response) => {
      isOver(response.config);
      net.callAnswered();
      return response;
    },
    async (error) => {
      isOver(error.config);
      await noteNet(error, net);
      return Promise.reject(error);
    },
  );
}
