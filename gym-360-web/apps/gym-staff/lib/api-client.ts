import axios, { type AxiosRequestConfig, type AxiosResponse } from 'axios';
import { getSession } from 'next-auth/react';
import { handleFeatureDisabledError } from '@gym360/ui';

const API_BASE = process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:8080/api/v1';

export const apiClient = axios.create({
  baseURL: API_BASE,
  headers: {
    'Content-Type': 'application/json',
  },
});

apiClient.interceptors.request.use(async (config) => {
  // In client context, get session from next-auth
  if (typeof window !== 'undefined') {
    const session = await getSession();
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
  (response) => response,
  (error) => {
    // Surface the backend's real error message (errors[0].message) on error.message
    // so toasts show e.g. "An account with this phone already exists..." instead of
    // axios's generic "Request failed with status code 400".
    const apiMsg = error?.response?.data?.errors?.[0]?.message;
    if (typeof apiMsg === 'string' && apiMsg) {
      error.message = apiMsg;
    }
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
