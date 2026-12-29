interface Credentials {
  email: string;
  password: string;
}

// Shown on both sites' sign-in pages. Only a refused password may read as a wrong one: the person would keep retyping it.
export const SITE_AWAY = 'Gym 360 could not be reached. Try again in a moment.';
export const SIGN_IN_CLOSED = 'This account cannot sign in.';

async function askServer(credentials: Credentials): Promise<Response> {
  const address = `${process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:8080/api/v1'}/identity/login`;
  const answer = await fetch(address, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(credentials),
  }).catch(() => null);
  if (!answer || answer.status >= 500) throw new Error(SITE_AWAY);
  return answer;
}

const signedInAs = (body: { data?: object | null }) => body.data ?? {};

const reasonIn = (body: { errors?: { message: string }[] }) => body.errors?.[0]?.message ?? SIGN_IN_CLOSED;

/**
 * Signs in at the server. Gives an empty object when the email or password is wrong; throws with the reason, in words
 * for the person, when the server is down, the account is closed to them (403: the password was right), or it has to wait after
 * too many wrong passwords (429).
 */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export async function logIn(credentials: Credentials): Promise<any> {
  const answer = await askServer(credentials);
  const body = (await answer.json().catch(() => null)) ?? {};
  if (answer.status === 403 || answer.status === 429) throw new Error(reasonIn(body));
  return answer.ok ? signedInAs(body) : {};
}
