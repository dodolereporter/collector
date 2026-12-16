import { test } from 'node:test';
import assert from 'node:assert/strict';
import { formatPrice } from '../lib/format.mjs';

// Intl remplace les espaces par des espaces insécables : on les normalise.
const clean = (s) => s.replace(/\s/g, ' ');

test('formate un prix en euros', () => {
  assert.equal(clean(formatPrice(1200)), '1 200,00 €');
});

test('garde deux décimales', () => {
  assert.equal(clean(formatPrice(89.9)), '89,90 €');
});
