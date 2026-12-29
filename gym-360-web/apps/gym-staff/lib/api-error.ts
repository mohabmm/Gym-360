import { pageLocale } from '@gym360/ui/lib/locale';
import { failureWords } from '@gym360/ui/lib/server-refusal';

type ApiErrorShape = {
  response?: { status?: number; data?: { errors?: { message?: string }[] } };
};

/** Why a call failed, in the language of the page, or `fallback` when the server gave no reason. */
export function apiErrorMessage(err: unknown, fallback: string): string {
  return failureWords(err, pageLocale()) ?? fallback;
}

/** HTTP status of a failed API call, when there was a response. */
export function apiErrorStatus(err: unknown): number | undefined {
  return (err as ApiErrorShape)?.response?.status;
}
