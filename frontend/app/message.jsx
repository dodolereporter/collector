// Bandeau d'erreur ou de succès lu dans l'URL (?erreur=...).
export default function Message({ error, success }) {
  if (error) return <p role="alert" style={{ color: '#b00020' }}>{error}</p>;
  if (success) return <p role="status" style={{ color: '#1b5e20' }}>{success}</p>;
  return null;
}
