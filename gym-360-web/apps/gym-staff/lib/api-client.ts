import axios, { type AxiosRequestConfig, type AxiosResponse } from 'axios';
import { handleFeatureDisabledError } from '@gym360/ui';
import { pageLocale } from '@gym360/ui/lib/locale';
import { noteNet, pageNet } from '@gym360/ui/lib/net-page';
import { failureWords } from '@gym360/ui/lib/server-refusal';
import { sessionNow } from '@gym360/ui/lib/session-now';

const API_BASE = process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:8080/api/v1';

export const apiClient = axios.create({
  baseURL: API_BASE,
  headers: {
    'Content-Type': 'application/json',
  },
});

apiClient.interceptors.request.use(async (config) => {
  if (typeof window !== 'undefined') {
    const session = await sessionNow();
    if (session?.accessToken) {
      config.headers.Authorization = `Bearer ${session.accessToken}`;
    }
    // Gym ID header for multi-gym scoping
    const gymId = session?.user?.gymId;
    if (gymId) {
      config.headers['X-Gym-Id'] = gymId;
    }
  }
  return config;
});

apiClient.interceptors.response.use(
  (response) => {
    pageNet.callAnswered();
    return response;
  },
  async (error) => {
    await noteNet(error);
    // error.message says what the server said, in the page's language ("An account with this phone
    // already exists..."), not axios's "Request failed with status code 400".
    error.message = failureWords(error, pageLocale()) ?? error.message;
    // 403 FEATURE_DISABLED:<key> → refresh the flags (the page/nav item disappears) and show a
    // friendly message instead of the raw server text.
    if (error.response?.status === 403) {
      handleFeatureDisabledError(error);
    }
    if (error.response?.status === 401 && typeof window !== 'undefined') {
      window.location.href = '/login';
    }
    return Promise.reject(error);
  }
);

// A fast double click presses a button twice before the page can switch it off: the same thing sent again
// while the first is still on its way is the same press, not a second payment (or package, or member).
const onTheWay = new Map<string, Promise<AxiosResponse>>();
const post = apiClient.post.bind(apiClient);

const sendOnce = (url: string, body?: unknown, config?: AxiosRequestConfig) => {
  if (body instanceof FormData) return post(url, body, config);
  const key = `${url} ${JSON.stringify(body)}`;
  const sent = onTheWay.get(key) ?? post(url, body, config).finally(() => onTheWay.delete(key));
  onTheWay.set(key, sent);
  return sent;
};
apiClient.post = sendOnce as typeof apiClient.post;

export default apiClient;
