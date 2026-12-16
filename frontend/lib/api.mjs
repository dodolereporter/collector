// Appels aux microservices, côté serveur seulement (jamais depuis le navigateur).
// Le navigateur parle au front Next.js ; le front parle aux services sur le réseau interne.

export const services = {
  identity: () => process.env.IDENTITY_URL || 'http://localhost:8081',
  catalog: () => process.env.CATALOG_URL || 'http://localhost:8082',
  order: () => process.env.ORDER_URL || 'http://localhost:8083',
  notification: () => process.env.NOTIFICATION_URL || 'http://localhost:8084',
};

/**
 * Appelle un service. Ne lève pas d'exception : retourne { ok, status, data }.
 * status = 0 si le service ne répond pas.
 */
export async function callApi(service, path, { method = 'GET', body, token } = {}) {
  const headers = { Accept: 'application/json' };
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  if (token) headers.Authorization = `Bearer ${token}`;
  try {
    const res = await fetch(`${services[service]()}${path}`, {
      method,
      headers,
      body: body === undefined ? undefined : JSON.stringify(body),
      cache: 'no-store',
      signal: AbortSignal.timeout(5000),
    });
    const text = await res.text();
    let data = null;
    try {
      data = text ? JSON.parse(text) : null;
    } catch {
      data = null;
    }
    return { ok: res.ok, status: res.status, data };
  } catch {
    return { ok: false, status: 0, data: null };
  }
}

/** Message d'erreur lisible pour l'utilisateur, à partir d'une réponse "Problem Details". */
export function errorMessage(result) {
  if (result.status === 0) return 'Service indisponible, réessayez plus tard.';
  if (result.status === 401) return 'Session expirée, reconnectez-vous.';
  if (result.data && typeof result.data.detail === 'string' && result.status < 500) return result.data.detail;
  if (result.status === 400) return 'Données invalides.';
  return 'Erreur inattendue, réessayez plus tard.';
}
