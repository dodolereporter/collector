// Règle métier Collector.shop : la plateforme prend 5 % sur chaque vente.
const COMMISSION_RATE = 0.05;

function toCents(euros) {
  return Math.round(euros * 100);
}

/**
 * Calcule la commission et le montant reversé au vendeur.
 * @param {number} price prix de vente en euros (> 0)
 */
function computeSale(price) {
  if (typeof price !== 'number' || !Number.isFinite(price) || price <= 0) {
    throw new RangeError('Le prix doit être un nombre positif');
  }
  const priceCents = toCents(price);
  const commissionCents = Math.round(priceCents * COMMISSION_RATE);
  return {
    price: priceCents / 100,
    commission: commissionCents / 100,
    sellerAmount: (priceCents - commissionCents) / 100,
  };
}

module.exports = { COMMISSION_RATE, computeSale };
