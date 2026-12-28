import axios, { type AxiosInstance, type AxiosError, type InternalAxiosRequestConfig } from 'axios';
import type { ApiResponse, ApiError } from '../types/api-response';
import { handleFeatureDisabledError } from './feature-flags/errors';

/** A call sent a second time, with the token that replaced the one that had run out. */
type Call = InternalAxiosRequestConfig & { renewedToken?: string };

let getAccessToken: (() => string | null) | undefined;
let getActiveGymId: (() => string | null) | undefined;
let onUnauthorized: (() => void) | undefined;
let renewToken: (() => Promise<string | null>) | undefined;

export function configureApiClient(config: {
  getAccessToken: () => string | null;
  getActiveGymId?: () => string | null;
  onUnauthorized?: () => void;
  /** The token the session has now: a new one when the old one had run out. */
  renewToken?: () => Promise<string | null>;
}): void {
  getAccessToken = config.getAccessToken;
  getActiveGymId = config.getActiveGymId;
  onUnauthorized = config.onUnauthorized;
  renewToken = config.renewToken;
}

export const apiClient: AxiosInstance = axios.create({
  baseURL: process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:8080/api/v1',
  timeout: 30000,
  headers: {
    'Content-Type': 'application/json',
    'Accept-Language': 'ar',
  },
});

apiClient.interceptors.request.use((config: Call) => {
  const token = config.renewedToken ?? getAccessToken?.();
  if (token) {
    config.headers.Authorization = `Bearer ${token}`;
  }
  const gymId = getActiveGymId?.();
  if (gymId) {
    config.headers['X-Gym-Id'] = gymId;
  }
  return config;
});

/**
 * A token runs out while the page is left open. The call it was refused for is sent once more with a new one;
 * null when there is no new one, and the person really has to sign in again.
 */
async function withNewToken(call: Call | undefined): Promise<Call | null> {
  if (!call || call.renewedToken) return null;
  const token = await renewToken?.().catch(() => null);
  return token && call.headers.Authorization !== `Bearer ${token}` ? { ...call, renewedToken: token } : null;
}

apiClient.interceptors.response.use(
  (response) => response,
  async (error) => {
    // Surface the backend's real error message (errors[0].message) on error.message
    // so toasts show the API error instead of axios's generic
    // "Request failed with status code 400".
    if (axios.isAxiosError(error)) {
      const body = (error as AxiosError<ApiResponse<unknown>>).response?.data;
      const apiMsg = body?.errors?.[0]?.message;
      if (typeof apiMsg === 'string' && apiMsg) {
        error.message = apiMsg;
      }
      if (error.response?.status === 401) {
        const again = await withNewToken(error.config);
        if (again) return apiClient(again);
        onUnauthorized?.();
      }
      if (error.response?.status === 403) {
        handleFeatureDisabledError(error);
      }
    }
    return Promise.reject(error);
  }
);

export async function apiGet<T>(url: string, params?: Record<string, unknown>): Promise<ApiResponse<T>> {
  const response = await apiClient.get<ApiResponse<T>>(url, { params });
  return response.data;
}

/** The calls that send something differ only in their verb. */
const sending = (verb: 'post' | 'put' | 'patch') =>
  async <T>(url: string, data?: unknown): Promise<ApiResponse<T>> => {
    const response = await apiClient[verb]<ApiResponse<T>>(url, data);
    return response.data;
  };

export const apiPost = sending('post');
export const apiPut = sending('put');
export const apiPatch = sending('patch');

export async function apiDelete<T>(url: string): Promise<ApiResponse<T>> {
  const response = await apiClient.delete<ApiResponse<T>>(url);
  return response.data;
}

function hasApiErrors(body: ApiResponse<unknown> | undefined): body is ApiResponse<unknown> & { errors: unknown[] } {
  return Array.isArray(body?.errors) && body.errors.length > 0;
}

/**
 * Extracts the typed ApiError[] from a failed axios request. Any axios/network failure is
 * collapsed into a single synthetic error so callers can always rely on the same shape.
 */
export function extractApiErrors(error: unknown): ApiError[] {
  if (axios.isAxiosError(error)) {
    const body = (error as AxiosError<ApiResponse<unknown>>).response?.data;
    if (hasApiErrors(body)) return body.errors as ApiError[];
    return [{ code: 'NETWORK_ERROR', message: error.message || 'Network request failed.' }];
  }
  return [{ code: 'UNKNOWN', message: 'An unexpected error occurred.' }];
}
