import { test, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import { callApi, errorMessage } from '../lib/api.mjs';

const realFetch = globalThis.fetch;
afterEach(() => { globalThis.fetch = realFetch; });

test('envoie le jeton et le corps JSON', async () => {
  let seen;
  globalThis.fetch = async (url, init) => {
    seen = { url, init };
    return new Response('{"id":1}', { status: 201 });
  };
  process.env.ORDER_URL = 'http://order:8080';
  const res = await callApi('order', '/api/orders', { method: 'POST', token: 'abc', body: { itemId: 1 } });
  assert.deepEqual(res, { ok: true, status: 201, data: { id: 1 } });
  assert.equal(seen.url, 'http://order:8080/api/orders');
  assert.equal(seen.init.headers.Authorization, 'Bearer abc');
  assert.equal(seen.init.body, '{"itemId":1}');
});

test('service injoignable : status 0', async () => {
  globalThis.fetch = async () => { throw new Error('ECONNREFUSED'); };
  const res = await callApi('catalog', '/api/items');
  assert.equal(res.status, 0);
  assert.equal(errorMessage(res), 'Service indisponible, réessayez plus tard.');
});

test('messages d\'erreur', () => {
  assert.equal(errorMessage({ status: 409, data: { detail: 'Article déjà vendu' } }), 'Article déjà vendu');
  assert.equal(errorMessage({ status: 400, data: null }), 'Données invalides.');
  assert.equal(errorMessage({ status: 401, data: null }), 'Session expirée, reconnectez-vous.');
  // Pas de détail technique affiché pour une erreur serveur.
  assert.equal(errorMessage({ status: 500, data: { detail: 'NullPointerException' } }), 'Erreur inattendue, réessayez plus tard.');
});
