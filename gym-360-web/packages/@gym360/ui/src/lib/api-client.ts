import axios, { type AxiosInstance, type AxiosError, type InternalAxiosRequestConfig } from 'axios';
import type { ApiResponse, ApiError } from '../types/api-response';
import { handleFeatureDisabledError } from './feature-flags/errors';
import { pageLocale } from './locale';
import { noteNet, pageNet } from './net-page';
import { failureWords, refusalWords } from './server-refusal';

/** A promise when the session has to be asked first: a token kept by the page is dead an hour after it was given. */
type AccessTokenGetter = () => string | null | Promise<string | null>;

let getAccessToken: AccessTokenGetter | undefined;
let getActiveGymId: (() => string | null) | undefined;
let onUnauthorized: (() => void) | undefined;

export function configureApiClient(config: {
  getAccessToken: AccessTokenGetter;
  getActiveGymId?: () => string | null;
  onUnauthorized?: () => void;
}): void {
  getAccessToken = config.getAccessToken;
  getActiveGymId = config.getActiveGymId;
  onUnauthorized = config.onUnauthorized;
}

export const apiClient: AxiosInstance = axios.create({
  baseURL: process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:8080/api/v1',
  timeout: 30000,
  headers: {
    'Content-Type': 'application/json',
    'Accept-Language': 'ar',
  },
});

apiClient.interceptors.request.use(async (config: InternalAxiosRequestConfig) => {
  const token = await getAccessToken?.();
  if (token) {
    config.headers.Authorization = `Bearer ${token}`;
  }
  const gymId = getActiveGymId?.();
  if (gymId) {
    config.headers['X-Gym-Id'] = gymId;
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
    // error.message says what the server said, in the page's language, not axios's
    // "Request failed with status code 400".
    error.message = failureWords(error, pageLocale()) ?? error.message;
    if (axios.isAxiosError(error)) {
      if (error.response?.status === 401) {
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

/** The server's reasons in the language of the page. */
const inPageWords = (errors: ApiError[], status?: number) =>
  errors.map((e) => ({ ...e, message: refusalWords({ ...e, status }, pageLocale()) ?? e.message }));

/**
 * Extracts the typed ApiError[] from a failed axios request. Any axios/network failure is
 * collapsed into a single synthetic error so callers can always rely on the same shape.
 */
export function extractApiErrors(error: unknown): ApiError[] {
  if (axios.isAxiosError(error)) {
    const body = (error as AxiosError<ApiResponse<unknown>>).response?.data;
    if (hasApiErrors(body)) return inPageWords(body.errors as ApiError[], error.response?.status);
    return [{ code: 'NETWORK_ERROR', message: error.message || 'Network request failed.' }];
  }
  return [{ code: 'UNKNOWN', message: failureWords(error, pageLocale()) ?? 'An unexpected error occurred.' }];
}
