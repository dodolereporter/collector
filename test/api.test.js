// Tests d'intégration : l'API HTTP complète, sans serveur réel.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const request = require('supertest');
const { createApp } = require('../src/app');

const app = createApp();

test('GET /health répond ok', async () => {
  const res = await request(app).get('/health').expect(200);
  assert.equal(res.body.status, 'ok');
});

test('GET /api/items liste les objets', async () => {
  const res = await request(app).get('/api/items').expect(200);
  assert.equal(res.body.length, 3);
});

test('GET /api/items?category=vinyles filtre par catégorie', async () => {
  const res = await request(app).get('/api/items?category=vinyles').expect(200);
  assert.equal(res.body.length, 1);
  assert.equal(res.body[0].category, 'vinyles');
});

test('GET /api/items/:id renvoie 404 si absent', async () => {
  await request(app).get('/api/items/999').expect(404);
});

test('GET /api/items/:id renvoie l\'objet', async () => {
  const res = await request(app).get('/api/items/2').expect(200);
  assert.equal(res.body.title, 'Vinyle Abbey Road 1969');
});

test('POST /api/sales/quote calcule la commission', async () => {
  const res = await request(app).post('/api/sales/quote').send({ price: 200 }).expect(200);
  assert.equal(res.body.commission, 10);
  assert.equal(res.body.sellerAmount, 190);
});

test('POST /api/sales/quote refuse un prix invalide', async () => {
  await request(app).post('/api/sales/quote').send({ price: -1 }).expect(400);
});

test('n\'expose pas l\'en-tête X-Powered-By', async () => {
  const res = await request(app).get('/health');
  assert.equal(res.headers['x-powered-by'], undefined);
});
