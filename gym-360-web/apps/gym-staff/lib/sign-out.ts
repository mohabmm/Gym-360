type SignOut = () => Promise<unknown>;
type GetSession = () => Promise<unknown>;

const MAX_TRIES = 3;

/**
 * Signs out and checks. A page that is still loading asks for the session, and an answer that lands
 * after the sign-out puts the session back: the next person at the desk would be signed in.
 */
export async function signOutFully(signOut: SignOut, getSession: GetSession) {
  for (let i = 0; i < MAX_TRIES; i++) {
    await signOut();
    if (!(await getSession())) return;
  }
}
