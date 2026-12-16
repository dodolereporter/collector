import { redirect } from 'next/navigation';
import { callApi } from '../../lib/api.mjs';
import { currentUser } from '../../lib/current-user.js';
import { formatPrice } from '../../lib/format.mjs';
import Message from '../message.jsx';

export const metadata = { title: 'Mon compte – Collector.shop' };
export const dynamic = 'force-dynamic';

export default async function ComptePage({ searchParams }) {
  const user = await currentUser();
  if (!user) redirect('/connexion');
  const params = await searchParams;
  // Les deux services sont appelés en parallèle.
  const [orders, notifications] = await Promise.all([
    callApi('order', '/api/orders', { token: user.token }),
    callApi('notification', '/api/notifications', { token: user.token }),
  ]);
  return (
    <>
      <h1>Mon compte</h1>
      <Message success={params.achat ? 'Achat confirmé. Merci !' : null} />

      <h2>Notifications</h2>
      {!notifications.ok ? (
        <p role="alert">Notifications indisponibles pour le moment.</p>
      ) : notifications.data.length === 0 ? (
        <p>Aucune notification.</p>
      ) : (
        <ul>
          {notifications.data.map((n) => <li key={n.id}>{n.message}</li>)}
        </ul>
      )}

      <h2>Mes achats</h2>
      {!orders.ok ? (
        <p role="alert">Commandes indisponibles pour le moment.</p>
      ) : orders.data.length === 0 ? (
        <p>Aucun achat.</p>
      ) : (
        <ul>
          {orders.data.map((o) => (
            <li key={o.id}>
              {o.itemTitle} : {formatPrice(o.price)} (dont commission {formatPrice(o.commission)})
            </li>
          ))}
        </ul>
      )}
    </>
  );
}
