import { formatPrice } from '../lib/format.mjs';

// La page est rendue côté serveur à chaque requête (données à jour).
export const dynamic = 'force-dynamic';

async function getItems() {
  const apiUrl = process.env.API_URL || 'http://localhost:8080';
  try {
    const res = await fetch(`${apiUrl}/api/items`, { cache: 'no-store' });
    if (!res.ok) return null;
    return await res.json();
  } catch {
    return null; // API indisponible : la page s'affiche quand même
  }
}

export default async function Home() {
  const items = await getItems();
  return (
    <main>
      <h1>Collector.shop</h1>
      <p>Objets de collection entre particuliers.</p>
      {items === null ? (
        <p role="alert">Le catalogue est indisponible pour le moment.</p>
      ) : (
        <ul>
          {items.map((item) => (
            <li key={item.id}>
              <strong>{item.title}</strong> ({item.category}) : {formatPrice(item.price)}
            </li>
          ))}
        </ul>
      )}
    </main>
  );
}
