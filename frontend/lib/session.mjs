// Lecture du jeton JWT stocké dans le cookie de session.
// Le front lit seulement le contenu (nom, rôle) pour l'affichage.
// La vraie vérification de la signature est faite par chaque microservice.

export const SESSION_COOKIE = 'collector_session';

/** Décode la partie "payload" d'un JWT. Retourne null si le jeton est mal formé ou expiré. */
export function readToken(token, now = Date.now()) {
  if (typeof token !== 'string') return null;
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  try {
    const payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8'));
    if (typeof payload.exp !== 'number' || payload.exp * 1000 <= now) return null;
    return {
      userId: payload.sub,
      name: payload.name,
      roles: Array.isArray(payload.roles) ? payload.roles : [],
      expiresAt: payload.exp,
    };
  } catch {
    return null;
  }
}
