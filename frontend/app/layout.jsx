import Link from 'next/link';
import { currentUser } from '../lib/current-user.js';
import { logout } from './actions.js';

export const metadata = {
  title: 'Collector.shop',
  description: 'Achat et vente d\'objets de collection entre particuliers',
};

export default async function RootLayout({ children }) {
  const user = await currentUser();
  return (
    <html lang="fr">
      <body style={{ fontFamily: 'system-ui, sans-serif', maxWidth: 720, margin: '2rem auto', padding: '0 1rem' }}>
        <header>
          <nav aria-label="Navigation principale" style={{ display: 'flex', gap: '1rem', alignItems: 'center' }}>
            <Link href="/"><strong>Collector.shop</strong></Link>
            <Link href="/vendre">Vendre</Link>
            {user ? (
              <>
                <Link href="/compte">Mon compte ({user.name})</Link>
                <form action={logout}>
                  <button type="submit">Se déconnecter</button>
                </form>
              </>
            ) : (
              <Link href="/connexion">Connexion</Link>
            )}
          </nav>
        </header>
        <main>{children}</main>
      </body>
    </html>
  );
}
