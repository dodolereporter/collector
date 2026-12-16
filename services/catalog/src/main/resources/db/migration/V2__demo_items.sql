-- Articles de démonstration (vendeur fictif "demo").
INSERT INTO items (title, description, category, price, seller_id, seller_name, status, created_at) VALUES
  ('Carte Pokémon Dracaufeu 1re édition', 'Carte en bon état, gardée sous pochette.', 'cartes', 1200.00, 'demo', 'Collector (démo)', 'AVAILABLE', CURRENT_TIMESTAMP),
  ('Vinyle Abbey Road 1969', 'Pressage original, pochette un peu usée.', 'vinyles', 350.00, 'demo', 'Collector (démo)', 'AVAILABLE', CURRENT_TIMESTAMP),
  ('Figurine Star Wars 1978', 'Figurine Kenner avec sa boîte.', 'figurines', 89.90, 'demo', 'Collector (démo)', 'AVAILABLE', CURRENT_TIMESTAMP);
