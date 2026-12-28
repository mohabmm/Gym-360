/** The site's server side of changing a password: it holds the session's refresh token, the page does not. */
export interface ServerSession { accessToken?: string; refreshToken?: string }

export interface ChangeRequest { currentPassword?: string; newPassword?: string }

const API_URL = process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:8080/api/v1';

/**
 * Sends it to the API with this browser's own session named, so it stays signed in while every
 * other one is signed out. Answers with the API's error code only, never its raw text.
 */
export async function forwardPasswordChange(session: ServerSession | null, change: ChangeRequest): Promise<{ status: number; code?: string }> {
  if (!session?.accessToken) return { status: 401 };
  try {
    const res = await fetch(`${API_URL}/identity/change-password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${session.accessToken}` },
      body: JSON.stringify({ currentPassword: change.currentPassword, newPassword: change.newPassword, refreshToken: session.refreshToken }),
    });
    if (res.ok) return { status: 200 };
    const body = await res.json().catch(() => ({}));
    return { status: res.status, code: body?.errors?.[0]?.code };
  } catch {
    return { status: 502 };
  }
}
