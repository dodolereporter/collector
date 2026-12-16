import { login, register } from '../actions.js';
import Message from '../message.jsx';

export const metadata = { title: 'Connexion – Collector.shop' };

export default async function ConnexionPage({ searchParams }) {
  const params = await searchParams;
  return (
    <>
      <h1>Connexion</h1>
      <Message error={params.erreur} />
      <form action={login} style={{ display: 'grid', gap: '0.5rem', maxWidth: 320 }}>
        <label htmlFor="login-email">E-mail</label>
        <input id="login-email" name="email" type="email" autoComplete="email" required />
        <label htmlFor="login-password">Mot de passe</label>
        <input id="login-password" name="password" type="password" autoComplete="current-password" required />
        <button type="submit">Se connecter</button>
      </form>

      <h2>Créer un compte</h2>
      <form action={register} style={{ display: 'grid', gap: '0.5rem', maxWidth: 320 }}>
        <label htmlFor="register-name">Nom affiché</label>
        <input id="register-name" name="displayName" maxLength={50} required />
        <label htmlFor="register-email">E-mail</label>
        <input id="register-email" name="email" type="email" autoComplete="email" required />
        <label htmlFor="register-password">Mot de passe (8 caractères minimum)</label>
        <input id="register-password" name="password" type="password" autoComplete="new-password"
          minLength={8} maxLength={72} required />
        <button type="submit">Créer mon compte</button>
      </form>
    </>
  );
}
