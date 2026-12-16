import { redirect } from 'next/navigation';
import { currentUser } from '../../lib/current-user.js';
import { sell } from '../actions.js';
import Message from '../message.jsx';

export const metadata = { title: 'Vendre – Collector.shop' };

export default async function VendrePage({ searchParams }) {
  if (!(await currentUser())) redirect('/connexion');
  const params = await searchParams;
  return (
    <>
      <h1>Vendre un objet</h1>
      <Message error={params.erreur} />
      <form action={sell} style={{ display: 'grid', gap: '0.5rem', maxWidth: 420 }}>
        <label htmlFor="title">Titre</label>
        <input id="title" name="title" maxLength={120} required />
        <label htmlFor="category">Catégorie</label>
        <select id="category" name="category" required>
          <option value="cartes">Cartes</option>
          <option value="vinyles">Vinyles</option>
          <option value="figurines">Figurines</option>
          <option value="jouets">Jouets</option>
          <option value="autres">Autres</option>
        </select>
        <label htmlFor="price">Prix (€)</label>
        <input id="price" name="price" inputMode="decimal" pattern="[0-9]+([.,][0-9]{1,2})?" required />
        <label htmlFor="description">Description</label>
        <textarea id="description" name="description" maxLength={2000} rows={4} />
        <p><small>Collector prend une commission de 5 % sur le prix de vente.</small></p>
        <button type="submit">Mettre en vente</button>
      </form>
    </>
  );
}
