'use server';

// Actions serveur (formulaires). Next.js vérifie l'origine de la requête (protection CSRF).
import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { revalidatePath } from 'next/cache';
import { callApi, errorMessage } from '../lib/api.mjs';
import { SESSION_COOKIE, readToken } from '../lib/session.mjs';

async function token() {
  const store = await cookies();
  return store.get(SESSION_COOKIE)?.value;
}

function fail(page, message) {
  redirect(`${page}?erreur=${encodeURIComponent(message)}`);
}

async function openSession(email, password) {
  const res = await callApi('identity', '/api/auth/login', { method: 'POST', body: { email, password } });
  if (!res.ok) return res;
  const store = await cookies();
  // Cookie httpOnly : le JavaScript du navigateur ne peut pas lire le jeton (protection XSS).
  store.set(SESSION_COOKIE, res.data.token, {
    httpOnly: true,
    secure: process.env.COOKIE_SECURE !== 'false',
    sameSite: 'lax',
    path: '/',
    maxAge: res.data.expiresIn,
  });
  return res;
}

export async function login(formData) {
  const res = await openSession(String(formData.get('email') || ''), String(formData.get('password') || ''));
  if (!res.ok) fail('/connexion', res.status === 401 ? 'E-mail ou mot de passe incorrect' : errorMessage(res));
  redirect('/');
}

export async function register(formData) {
  const email = String(formData.get('email') || '');
  const password = String(formData.get('password') || '');
  const res = await callApi('identity', '/api/auth/register', {
    method: 'POST',
    body: { email, password, displayName: String(formData.get('displayName') || '') },
  });
  if (!res.ok) fail('/connexion', errorMessage(res));
  await openSession(email, password);
  redirect('/compte');
}

export async function logout() {
  const store = await cookies();
  store.delete(SESSION_COOKIE);
  redirect('/');
}

export async function buy(formData) {
  const jwt = await token();
  if (!readToken(jwt)) redirect('/connexion');
  const res = await callApi('order', '/api/orders', {
    method: 'POST',
    token: jwt,
    body: { itemId: Number(formData.get('itemId')) },
  });
  if (!res.ok) fail('/', errorMessage(res));
  revalidatePath('/');
  redirect('/compte?achat=ok');
}

export async function sell(formData) {
  const jwt = await token();
  if (!readToken(jwt)) redirect('/connexion');
  const res = await callApi('catalog', '/api/items', {
    method: 'POST',
    token: jwt,
    body: {
      title: String(formData.get('title') || ''),
      description: String(formData.get('description') || ''),
      category: String(formData.get('category') || ''),
      price: Number(String(formData.get('price') || '').replace(',', '.')),
    },
  });
  if (!res.ok) fail('/vendre', errorMessage(res));
  redirect('/?publie=ok');
}
