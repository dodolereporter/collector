// Tests unitaires : règle de commission de 5 %.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { computeSale, COMMISSION_RATE } = require('../src/commission');

test('le taux de commission est 5 %', () => {
  assert.equal(COMMISSION_RATE, 0.05);
});

test('calcule la commission et la part du vendeur', () => {
  assert.deepEqual(computeSale(100), { price: 100, commission: 5, sellerAmount: 95 });
});

test('arrondit au centime', () => {
  assert.deepEqual(computeSale(89.9), { price: 89.9, commission: 4.5, sellerAmount: 85.4 });
});

test('refuse un prix nul, négatif ou invalide', () => {
  for (const bad of [0, -10, 'abc', Number.NaN, undefined]) {
    assert.throws(() => computeSale(bad), RangeError);
  }
});
