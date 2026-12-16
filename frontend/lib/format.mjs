// Formate un prix en euros, à la française (ex. « 1 200,00 € »).
export function formatPrice(value) {
  return new Intl.NumberFormat('fr-FR', { style: 'currency', currency: 'EUR' }).format(value);
}

// Commission Collector affichée à l'acheteur (la vraie règle est dans l'API).
export const COMMISSION_RATE = 0.05;
