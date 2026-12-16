import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readToken } from '../lib/session.mjs';

const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
const jwt = (payload) => `${b64({ alg: 'RS256' })}.${b64(payload)}.signature`;
const now = Date.UTC(2027, 0, 1);

test('lit le contenu d\'un jeton valide', () => {
  const user = readToken(jwt({ sub: '7', name: 'Alice', roles: ['USER'], exp: now / 1000 + 60 }), now);
  assert.deepEqual(user, { userId: '7', name: 'Alice', roles: ['USER'], expiresAt: now / 1000 + 60 });
});

test('refuse un jeton expiré', () => {
  assert.equal(readToken(jwt({ sub: '7', exp: now / 1000 - 1 }), now), null);
});

test('refuse un jeton mal formé', () => {
  assert.equal(readToken(undefined), null);
  assert.equal(readToken('abc'), null);
  assert.equal(readToken('a.!!!.c'), null);
});
