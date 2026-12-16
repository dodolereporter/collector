import { cookies } from 'next/headers';
import { SESSION_COOKIE, readToken } from './session.mjs';

/** Utilisateur connecté (ou null) et son jeton, lus depuis le cookie httpOnly. */
export async function currentUser() {
  const store = await cookies();
  const token = store.get(SESSION_COOKIE)?.value;
  const user = readToken(token);
  return user ? { ...user, token } : null;
}
