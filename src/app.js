const express = require('express');
const { computeSale } = require('./commission');

// Données fictives en mémoire (pas de base de données pour la démo).
const items = [
  { id: 1, title: 'Carte Pokémon Dracaufeu 1re édition', category: 'cartes', price: 1200 },
  { id: 2, title: 'Vinyle Abbey Road 1969', category: 'vinyles', price: 350 },
  { id: 3, title: 'Figurine Star Wars 1978', category: 'figurines', price: 89.9 },
];

function createApp() {
  const app = express();
  app.disable('x-powered-by');
  app.use(express.json({ limit: '10kb' }));

  app.get('/health', (_req, res) => {
    res.json({ status: 'ok', version: process.env.APP_VERSION || 'dev' });
  });

  app.get('/api/items', (req, res) => {
    const { category } = req.query;
    const result = category ? items.filter((i) => i.category === category) : items;
    res.json(result);
  });

  app.get('/api/items/:id', (req, res) => {
    const item = items.find((i) => i.id === Number(req.params.id));
    if (!item) return res.status(404).json({ error: 'Objet introuvable' });
    return res.json(item);
  });

  app.post('/api/sales/quote', (req, res) => {
    try {
      return res.json(computeSale(req.body?.price));
    } catch (err) {
      return res.status(400).json({ error: err.message });
    }
  });

  return app;
}

module.exports = { createApp };
