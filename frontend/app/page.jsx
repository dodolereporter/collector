import { formatPrice } from '../lib/format.mjs';
import { callApi } from '../lib/api.mjs';
import { currentUser } from '../lib/current-user.js';
import { buy } from './actions.js';
import Message from './message.jsx';

// La page est rendue côté serveur à chaque requête (données à jour).
export const dynamic = 'force-dynamic';

export default async function Home({ searchParams }) {
  const params = await searchParams;
  const [res, user] = await Promise.all([callApi('catalog', '/api/items'), currentUser()]);
  const items = res.ok ? res.data : null;
  return (
    <>
      <h1>Objets de collection entre particuliers</h1>
      <Message error={params.erreur} success={params.publie ? 'Votre article est en ligne.' : null} />
      {items === null ? (
        <p role="alert">Le catalogue est indisponible pour le moment.</p>
      ) : (
        <ul>
          {items.map((item) => (
            <li key={item.id} style={{ marginBottom: '0.75rem' }}>
              <strong>{item.title}</strong> ({item.category}) : {formatPrice(item.price)}
              <br />
              <small>Vendu par {item.sellerName}</small>
              {user && user.userId !== item.sellerId && (
                <form action={buy} style={{ display: 'inline', marginLeft: '0.5rem' }}>
                  <input type="hidden" name="itemId" value={item.id} />
                  <button type="submit">Acheter</button>
                </form>
              )}
            </li>
          ))}
        </ul>
      )}
    </>
  );
}
